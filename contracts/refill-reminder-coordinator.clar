;; Refill Reminder Coordinator Smart Contract
;; Manages prescription refill reminders, patient engagement, and medication adherence tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-no-refills (err u105))
(define-constant err-already-processed (err u106))

;; Prescription status codes
(define-constant status-active u1)
(define-constant status-pending-refill u2)
(define-constant status-expired u3)
(define-constant status-completed u4)

;; Request status codes
(define-constant request-pending u1)
(define-constant request-approved u2)
(define-constant request-ready u3)
(define-constant request-picked-up u4)
(define-constant request-denied u5)

;; Data Variables
(define-data-var prescription-count uint u0)
(define-data-var reminder-count uint u0)
(define-data-var request-count uint u0)
(define-data-var schedule-count uint u0)

;; Data Maps
(define-map prescriptions
  { prescription-id: (string-ascii 50) }
  {
    patient: principal,
    medication-name: (string-ascii 200),
    days-supply: uint,
    refills-remaining: uint,
    last-fill-date: uint,
    next-refill-due: uint,
    status: uint,
    registration-date: uint,
    registered-by: principal
  }
)

(define-map reminder-schedules
  { schedule-id: uint }
  {
    prescription-id: (string-ascii 50),
    reminder-type: (string-ascii 50),
    days-before-due: uint,
    is-active: bool,
    last-sent: uint,
    next-send: uint,
    send-count: uint
  }
)

(define-map reminder-history
  { reminder-id: uint }
  {
    prescription-id: (string-ascii 50),
    patient: principal,
    sent-date: uint,
    reminder-type: (string-ascii 50),
    acknowledged: bool,
    acknowledged-date: uint
  }
)

(define-map refill-requests
  { request-id: uint }
  {
    prescription-id: (string-ascii 50),
    patient: principal,
    request-date: uint,
    status: uint,
    processed-by: (optional principal),
    processed-date: uint,
    pickup-date: uint,
    notes: (string-ascii 500)
  }
)

(define-map patient-adherence
  { patient: principal }
  {
    total-prescriptions: uint,
    on-time-refills: uint,
    late-refills: uint,
    missed-refills: uint,
    adherence-percentage: uint,
    last-calculated: uint
  }
)

(define-map authorized-staff
  { user: principal }
  { authorized: bool }
)

(define-map patient-prescriptions
  { patient: principal, index: uint }
  { prescription-id: (string-ascii 50) }
)

(define-map patient-prescription-count
  { patient: principal }
  { count: uint }
)

;; Authorization Functions
(define-public (add-authorized-staff (user principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-staff { user: user } { authorized: true }))
  )
)

(define-public (remove-authorized-staff (user principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-staff { user: user } { authorized: false }))
  )
)

(define-private (is-authorized (user principal))
  (or
    (is-eq user contract-owner)
    (default-to false (get authorized (map-get? authorized-staff { user: user })))
  )
)

;; Prescription Management Functions
(define-public (register-prescription
  (prescription-id (string-ascii 50))
  (patient principal)
  (medication-name (string-ascii 200))
  (days-supply uint)
  (refills-remaining uint))
  (let
    ((patient-rx-count (default-to u0 (get count (map-get? patient-prescription-count { patient: patient })))))
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-none (map-get? prescriptions { prescription-id: prescription-id })) err-already-exists)
    (asserts! (> days-supply u0) err-invalid-data)
    
    (map-set prescriptions
      { prescription-id: prescription-id }
      {
        patient: patient,
        medication-name: medication-name,
        days-supply: days-supply,
        refills-remaining: refills-remaining,
        last-fill-date: block-height,
        next-refill-due: (+ block-height days-supply),
        status: status-active,
        registration-date: block-height,
        registered-by: tx-sender
      }
    )
    
    (map-set patient-prescriptions
      { patient: patient, index: patient-rx-count }
      { prescription-id: prescription-id }
    )
    
    (map-set patient-prescription-count
      { patient: patient }
      { count: (+ patient-rx-count u1) }
    )
    
    (var-set prescription-count (+ (var-get prescription-count) u1))
    (ok true)
  )
)

(define-public (update-prescription-status
  (prescription-id (string-ascii 50))
  (new-status uint))
  (let
    ((prescription-data (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) err-not-found)))
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (<= new-status status-completed) err-invalid-data)
    
    (map-set prescriptions
      { prescription-id: prescription-id }
      (merge prescription-data { status: new-status })
    )
    (ok true)
  )
)

;; Reminder Schedule Functions
(define-public (schedule-reminder
  (prescription-id (string-ascii 50))
  (days-before-due uint)
  (reminder-type (string-ascii 50)))
  (let
    (
      (schedule-id (+ (var-get schedule-count) u1))
      (prescription-data (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) err-not-found))
      (next-due (get next-refill-due prescription-data))
    )
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (< days-before-due (get days-supply prescription-data)) err-invalid-data)
    
    (map-set reminder-schedules
      { schedule-id: schedule-id }
      {
        prescription-id: prescription-id,
        reminder-type: reminder-type,
        days-before-due: days-before-due,
        is-active: true,
        last-sent: u0,
        next-send: (if (> next-due days-before-due) (- next-due days-before-due) block-height),
        send-count: u0
      }
    )
    
    (var-set schedule-count schedule-id)
    (ok schedule-id)
  )
)

(define-public (deactivate-reminder-schedule (schedule-id uint))
  (let
    ((schedule-data (unwrap! (map-get? reminder-schedules { schedule-id: schedule-id }) err-not-found)))
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    
    (map-set reminder-schedules
      { schedule-id: schedule-id }
      (merge schedule-data { is-active: false })
    )
    (ok true)
  )
)

;; Reminder Sending Functions
(define-public (send-reminder
  (prescription-id (string-ascii 50))
  (reminder-type (string-ascii 50)))
  (let
    (
      (reminder-id (+ (var-get reminder-count) u1))
      (prescription-data (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) err-not-found))
      (patient (get patient prescription-data))
    )
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    
    (map-set reminder-history
      { reminder-id: reminder-id }
      {
        prescription-id: prescription-id,
        patient: patient,
        sent-date: block-height,
        reminder-type: reminder-type,
        acknowledged: false,
        acknowledged-date: u0
      }
    )
    
    (var-set reminder-count reminder-id)
    (ok reminder-id)
  )
)

(define-public (acknowledge-reminder (reminder-id uint))
  (let
    ((reminder-data (unwrap! (map-get? reminder-history { reminder-id: reminder-id }) err-not-found)))
    
    (asserts! (is-eq tx-sender (get patient reminder-data)) err-unauthorized)
    
    (map-set reminder-history
      { reminder-id: reminder-id }
      (merge reminder-data {
        acknowledged: true,
        acknowledged-date: block-height
      })
    )
    (ok true)
  )
)

;; Refill Request Functions
(define-public (process-refill-request
  (prescription-id (string-ascii 50))
  (patient principal))
  (let
    (
      (request-id (+ (var-get request-count) u1))
      (prescription-data (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) err-not-found))
    )
    
    (asserts! (is-eq (get patient prescription-data) patient) err-unauthorized)
    (asserts! (> (get refills-remaining prescription-data) u0) err-no-refills)
    (asserts! (is-eq (get status prescription-data) status-active) err-invalid-data)
    
    (map-set refill-requests
      { request-id: request-id }
      {
        prescription-id: prescription-id,
        patient: patient,
        request-date: block-height,
        status: request-pending,
        processed-by: none,
        processed-date: u0,
        pickup-date: u0,
        notes: ""
      }
    )
    
    (map-set prescriptions
      { prescription-id: prescription-id }
      (merge prescription-data { status: status-pending-refill })
    )
    
    (var-set request-count request-id)
    (ok request-id)
  )
)

(define-public (approve-refill-request
  (request-id uint)
  (notes (string-ascii 500)))
  (let
    ((request-data (unwrap! (map-get? refill-requests { request-id: request-id }) err-not-found)))
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request-data) request-pending) err-already-processed)
    
    (map-set refill-requests
      { request-id: request-id }
      (merge request-data {
        status: request-approved,
        processed-by: (some tx-sender),
        processed-date: block-height,
        notes: notes
      })
    )
    (ok true)
  )
)

(define-public (mark-ready-for-pickup (request-id uint))
  (let
    ((request-data (unwrap! (map-get? refill-requests { request-id: request-id }) err-not-found)))
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request-data) request-approved) err-invalid-data)
    
    (map-set refill-requests
      { request-id: request-id }
      (merge request-data { status: request-ready })
    )
    (ok true)
  )
)

(define-public (confirm-pickup (request-id uint))
  (let
    (
      (request-data (unwrap! (map-get? refill-requests { request-id: request-id }) err-not-found))
      (prescription-id (get prescription-id request-data))
      (prescription-data (unwrap! (map-get? prescriptions { prescription-id: prescription-id }) err-not-found))
      (new-refills (- (get refills-remaining prescription-data) u1))
      (days-supply (get days-supply prescription-data))
    )
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request-data) request-ready) err-invalid-data)
    
    (map-set refill-requests
      { request-id: request-id }
      (merge request-data {
        status: request-picked-up,
        pickup-date: block-height
      })
    )
    
    (map-set prescriptions
      { prescription-id: prescription-id }
      (merge prescription-data {
        refills-remaining: new-refills,
        last-fill-date: block-height,
        next-refill-due: (+ block-height days-supply),
        status: (if (is-eq new-refills u0) status-completed status-active)
      })
    )
    
    (ok true)
  )
)

;; Adherence Calculation Functions
(define-public (update-adherence-metrics (patient principal))
  (let
    (
      (current-metrics (default-to
        {
          total-prescriptions: u0,
          on-time-refills: u0,
          late-refills: u0,
          missed-refills: u0,
          adherence-percentage: u0,
          last-calculated: u0
        }
        (map-get? patient-adherence { patient: patient })
      ))
    )
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    
    (map-set patient-adherence
      { patient: patient }
      (merge current-metrics { last-calculated: block-height })
    )
    (ok true)
  )
)

(define-public (record-adherence-event
  (patient principal)
  (event-type (string-ascii 20)))
  (let
    (
      (current-metrics (default-to
        {
          total-prescriptions: u0,
          on-time-refills: u0,
          late-refills: u0,
          missed-refills: u0,
          adherence-percentage: u0,
          last-calculated: u0
        }
        (map-get? patient-adherence { patient: patient })
      ))
    )
    
    (asserts! (is-authorized tx-sender) err-unauthorized)
    
    (if (is-eq event-type "on-time")
      (map-set patient-adherence
        { patient: patient }
        (merge current-metrics { on-time-refills: (+ (get on-time-refills current-metrics) u1) })
      )
      (if (is-eq event-type "late")
        (map-set patient-adherence
          { patient: patient }
          (merge current-metrics { late-refills: (+ (get late-refills current-metrics) u1) })
        )
        (map-set patient-adherence
          { patient: patient }
          (merge current-metrics { missed-refills: (+ (get missed-refills current-metrics) u1) })
        )
      )
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-prescription-details (prescription-id (string-ascii 50)))
  (ok (map-get? prescriptions { prescription-id: prescription-id }))
)

(define-read-only (get-reminder-schedule (schedule-id uint))
  (ok (map-get? reminder-schedules { schedule-id: schedule-id }))
)

(define-read-only (get-reminder-history (reminder-id uint))
  (ok (map-get? reminder-history { reminder-id: reminder-id }))
)

(define-read-only (get-refill-request (request-id uint))
  (ok (map-get? refill-requests { request-id: request-id }))
)

(define-read-only (get-patient-adherence (patient principal))
  (ok (map-get? patient-adherence { patient: patient }))
)

(define-read-only (get-patient-prescription (patient principal) (index uint))
  (ok (map-get? patient-prescriptions { patient: patient, index: index }))
)

(define-read-only (get-patient-prescription-count (patient principal))
  (ok (default-to u0 (get count (map-get? patient-prescription-count { patient: patient }))))
)

(define-read-only (get-prescription-count)
  (ok (var-get prescription-count))
)

(define-read-only (get-reminder-count)
  (ok (var-get reminder-count))
)

(define-read-only (get-request-count)
  (ok (var-get request-count))
)

(define-read-only (get-schedule-count)
  (ok (var-get schedule-count))
)

(define-read-only (is-staff-authorized (user principal))
  (ok (is-authorized user))
)


;; title: refill-reminder-coordinator
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

