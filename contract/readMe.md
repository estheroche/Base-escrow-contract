# Real Estate Escrow Smart Contract

A secure, blockchain-based escrow solution for real estate transactions built on Base - Coinbase's Ethereum L2 network.
Overview
This smart contract provides a trustless escrow service for property sales, ensuring that funds are held securely until all transaction conditions are met. It includes verification steps for title, documents, and property inspection before releasing payment.
Built on Base Chain - Leveraging Coinbase's Layer 2 solution for fast, low-cost transactions while maintaining Ethereum's security.
Why Base?

Low Transaction Costs: Significantly reduced gas fees compared to Ethereum mainnet
Fast Confirmations: Near-instant transaction finality
EVM Compatible: Full Solidity support with familiar developer tools
Secure: Inherits Ethereum's security through optimistic rollup technology
Scalable: Handle high transaction volumes without congestion
Easy Onboarding: Seamless integration with Coinbase and popular wallets

## Features

Secure Fund Holding: Buyer's funds are locked in the contract until all conditions are satisfied
Multi-Stage Verification: Title verification, document submission, and property inspection
Authorized Parties: Support for verified notaries and inspectors
Dispute Resolution: Built-in arbitration mechanism for contested transactions
Deadline Management: Automatic refund capability if deadlines are not met
Transparent Fees: Fixed percentage-based escrow fee (default 1%, max 5%)
Event Logging: Complete audit trail of all transaction activities

## Transaction States

AWAITING_DEPOSIT - Initial state, waiting for buyer to deposit funds
AWAITING_VERIFICATION - Funds deposited, awaiting verifications
AWAITING_DOCUMENTS - All verifications complete, ready for final confirmation
COMPLETED - Transaction completed successfully
REFUNDED - Funds returned to buyer
DISPUTED - Transaction in dispute, requires arbitration
