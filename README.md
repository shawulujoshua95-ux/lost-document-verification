
A blockchain-based solution for verifying the authenticity of lost certificates, identification documents, and other official records.

## Overview

This system allows authorized issuers (government agencies, educational institutions, employers) to register documents on-chain. When someone loses their physical document, they can prove its legitimate issuance by querying the blockchain record. The system maintains an immutable ledger of document metadata without storing sensitive personal information.

## Key Features

- **Document Registration**: Authorized issuers can register document metadata on-chain
- **Verification**: Anyone can verify if a document was legitimately issued by checking its hash
- **Lost Document Claims**: Document holders can report their documents as lost
- **Issuer Management**: Admin can authorize and revoke issuer privileges
- **Audit Trail**: Complete history of document lifecycle events
- **Privacy-Focused**: Only stores document hashes and metadata, not actual content

## Use Cases

- Replacing lost university degrees
- Verifying employment certificates after company closure
- Confirming identity documents when originals are lost
- Authenticating professional licenses
- Validating government-issued permits

## How It Works

1. **Issuer Authorization**: System admin authorizes trusted document issuers
2. **Document Registration**: Issuers register documents with cryptographic hashes
3. **Verification**: Anyone can verify a document's authenticity using its hash
4. **Loss Reporting**: Holders can mark documents as lost for additional security
5. **Replacement Process**: Verified records enable issuing replacement documents

## Smart Contract Functions

### Administrative
- `initialize` - Set up the contract with initial admin
- `authorize-issuer` - Grant issuer privileges
- `revoke-issuer` - Remove issuer privileges
- `update-admin` - Transfer admin rights

### Document Management
- `register-document` - Record new document issuance
- `mark-as-lost` - Report document as lost
- `verify-document` - Check document authenticity
- `revoke-document` - Invalidate a document

### Queries
- `get-document-info` - Retrieve document details
- `is-authorized-issuer` - Check issuer status
- `get-issuer-stats` - View issuer activity

## Technical Details

- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- Uses SHA256 hashing for document fingerprints
- Implements role-based access control

## Security Considerations

- Only authorized issuers can register documents
- Document hashes ensure tamper-proof verification
- Lost document marking prevents fraudulent claims
- Admin controls prevent unauthorized issuer addition
