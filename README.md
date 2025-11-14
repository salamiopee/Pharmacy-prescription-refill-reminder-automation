# Pharmacy Prescription Refill Reminder Automation

A blockchain-based patient engagement platform for managing prescription refill notifications, processing refill requests, tracking patient responses, and improving medication adherence.

## Overview

This smart contract system automates the prescription refill reminder process, enabling pharmacies to send timely notifications, process patient refill requests efficiently, and maintain comprehensive records of patient engagement. The platform helps reduce gaps in therapy and improves overall medication adherence rates.

## Features

### Automated Refill Reminders
- Schedule refill reminders based on prescription fill dates and days supply
- Send notifications at configurable intervals before refills are due
- Track reminder delivery and patient acknowledgment
- Support for multiple reminder attempts

### Refill Request Processing
- Accept and process patient refill requests
- Validate prescription eligibility and refills remaining
- Track refill authorization status
- Coordinate with prescribers for renewals when needed

### Patient Response Tracking
- Monitor patient acknowledgment of reminders
- Record refill request submissions
- Track pickup confirmations
- Identify patients with missed refills

### Adherence Monitoring
- Calculate medication possession ratio (MPR)
- Identify gaps in therapy
- Generate adherence reports
- Flag non-adherent patients for intervention

### Prescription Management
- Maintain prescription details and refill history
- Track refills remaining and expiration dates
- Monitor controlled substance schedules
- Support for synchronization programs

## Smart Contract Architecture

The system consists of one main contract:

### refill-reminder-coordinator
Coordinates all refill reminder operations, patient engagement tracking, refill request processing, and adherence monitoring.

**Key Functions:**
- `register-prescription`: Add new prescriptions to the reminder system
- `schedule-reminder`: Create automated refill reminder schedules
- `send-reminder`: Trigger refill reminder notifications
- `process-refill-request`: Handle patient refill requests
- `confirm-pickup`: Record prescription pickup completion
- `update-prescription-status`: Modify prescription state
- `calculate-adherence`: Compute patient adherence metrics
- `get-prescription-details`: Retrieve prescription information
- `get-reminder-history`: View reminder notification history

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime for development and testing
- Node.js and npm (for testing framework)

### Setup
```bash
# Clone the repository
git clone <repository-url>
cd Pharmacy-prescription-refill-reminder-automation

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

## Usage

### Registering a Prescription
```clarity
(contract-call? .refill-reminder-coordinator register-prescription
  "RX12345"
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
  "Lisinopril 10mg"
  u30
  u5)
```

### Scheduling a Refill Reminder
```clarity
(contract-call? .refill-reminder-coordinator schedule-reminder
  "RX12345"
  u7
  "refill-due")
```

### Processing a Refill Request
```clarity
(contract-call? .refill-reminder-coordinator process-refill-request
  "RX12345"
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Data Models

### Prescription Record
- Prescription ID
- Patient Principal
- Medication Name
- Days Supply
- Refills Remaining
- Last Fill Date
- Next Refill Due Date
- Prescription Status
- Registration Date

### Reminder Schedule
- Schedule ID
- Prescription ID
- Reminder Type
- Days Before Due
- Is Active
- Last Sent Date
- Next Send Date

### Refill Request
- Request ID
- Prescription ID
- Patient Principal
- Request Date
- Request Status
- Pickup Date
- Processed By

### Adherence Metrics
- Patient Principal
- Total Prescriptions
- On-Time Refills
- Late Refills
- Missed Refills
- Adherence Percentage
- Last Calculated Date

## Security Considerations

- Patient data privacy protection with principal-based access
- Pharmacy staff authorization for prescription management
- Immutable audit trail for all refill activities
- Validation of prescription eligibility before processing
- Secure storage of medication adherence data

## Testing

The project includes comprehensive unit tests:

```bash
# Run all tests
clarinet test

# Run specific test
clarinet test tests/refill-reminder-coordinator_test.ts
```

## Contributing

Contributions are welcome! Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Support

For issues, questions, or contributions, please open an issue on the GitHub repository.

## Acknowledgments

Built with Clarity smart contract language on the Stacks blockchain, ensuring transparency, security, and reliability in pharmacy patient engagement operations.
