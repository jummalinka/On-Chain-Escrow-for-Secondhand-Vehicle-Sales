# 🚗 On-Chain Escrow for Secondhand Vehicle Sales

A secure smart contract for peer-to-peer vehicle transactions with VIN verification and multi-stage inspection system built on Stacks blockchain.

## ✨ Features

- 🔒 **Secure Escrow**: Funds held in smart contract until all conditions met
- 🔍 **VIN Verification**: Vehicle identification number validation
- 📋 **Multi-Stage Inspections**: 3-phase inspection process with independent inspector
- 💰 **Staged Payment Release**: Automatic payment after successful inspections
- ⚖️ **Dispute Resolution**: Built-in dispute mechanism with admin oversight
- 🛡️ **Automatic Refunds**: Instant refunds on failed inspections

## 🏗️ Contract Architecture

### Inspection Stages
1. **Stage 1**: Basic vehicle condition check
2. **Stage 2**: Mechanical inspection (engine, brakes, etc.)
3. **Stage 3**: Final verification and paperwork review

### Transaction States
- `created` - Escrow created, awaiting seller confirmation
- `confirmed` - Seller confirmed vehicle details
- `inspected` - All inspections passed
- `failed` - Inspection failed, buyer refunded
- `disputed` - Dispute initiated by buyer/seller
- `completed` - Payment released to seller
- `refunded` - Funds returned to buyer

## 🚀 Usage

### Creating an Escrow

```clarity
(contract-call? .vehicle-escrow create-escrow 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; seller
  'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE  ;; inspector
  "1HGBH41JXMN109186"                           ;; VIN
  "Honda"                                        ;; make
  "Civic"                                        ;; model
  u2018                                          ;; year
  u50000000)                                     ;; amount in microSTX
```

### Seller Confirmation

```clarity
(contract-call? .vehicle-escrow seller-confirm-details u1)
```

### Inspector Actions

```clarity
;; Conduct inspection for each stage (1-3)
(contract-call? .vehicle-escrow conduct-inspection 
  u1                          ;; escrow-id
  u1                          ;; stage (1, 2, or 3)
  true                        ;; passed
  "Vehicle in good condition") ;; inspection report
```

### Dispute Handling

```clarity
;; Initiate dispute (buyer or seller)
(contract-call? .vehicle-escrow initiate-dispute 
  u1 
  "Vehicle not as described")

;; Resolve dispute (contract owner only)
(contract-call? .vehicle-escrow resolve-dispute 
  u1 
  "Dispute resolved in favor of buyer" 
  true) ;; true = refund buyer, false = pay seller
```

## 📊 Read-Only Functions

```clarity
;; Get escrow details
(contract-call? .vehicle-escrow get-escrow u1)

;; Get inspection report
(contract-call? .vehicle-escrow get-inspection-report u1 u2)

;; Get dispute information
(contract-call? .vehicle-escrow get-dispute u1)

;; Get next escrow ID
(contract-call? .vehicle-escrow get-next-escrow-id)
```

## 💡 How It Works

1. **🔐 Buyer Creates Escrow**: Deposits funds and specifies vehicle details with VIN
2. **✅ Seller Confirms**: Seller validates the vehicle information is correct
3. **🔍 Multi-Stage Inspection**: Independent inspector performs 3-stage verification
4. **💸 Automatic Payment**: Upon successful completion of all inspections, payment is released
5. **🛡️ Protection**: Failed inspections trigger automatic refunds, disputes can be resolved by contract admin

## 🔧 Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js & npm

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## 🏢 Contract Details

- **Contract Fee**: 2.5% of transaction amount
- **Dispute Deadline**: 1440 blocks (~10 days) after creation
- **Supported VIN Length**: 17 characters (standard format)
- **Maximum Report Length**: 500 characters per inspection

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Commit changes
4. Push to branch  
5. Create Pull Request

## 📝 License

MIT License - see LICENSE file for details

---

*Built with ❤️ on Stacks blockchain for safer vehicle transactions*
