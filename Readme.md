# ⚡ GridShare

Decentralized peer-to-peer solar energy marketplace on **Avalanche Fuji**.

## Problem
Households with rooftop solar often sell surplus power back to the grid at very low rates, while neighbors pay much higher retail prices. There is no transparent, direct way for neighbors to trade energy.

## Solution
GridShare lets households trade surplus solar energy directly, with escrow, automatic settlement and an on-chain record of every trade.

## How it works
1. Seller registers surplus kWh and a price (`registerOffer`)
2. Buyer submits a request with a max price (`createRequest`)
3. AI matcher recommends the best pair, and the contract matches them (`matchTrade`)
4. Buyer deposits USDC into escrow (`fundTrade`)
5. Seller submits a simulated meter reading (`submitMeterReading`)
6. Contract pays the seller for delivered kWh, refunds the buyer for the rest, and updates the CO₂ counter

## AI module
- Match scoring: ranks offer-request pairs by price gap and quantity fit
- Dynamic pricing: suggests a price from the live supply/demand ratio
- Carbon estimate: kWh traded × 400 g CO₂/kWh grid factor

## Deployed contracts (Avalanche Fuji, Chain ID 43113)
| Contract | Address |
|---|---|
| GridShare | 0x88946A8f81E32236b44aFc677D667af7692F822f |
| MockUSDC (test token) | 0x559E2945ECB528A6d7C64f9c53b8b8e95edD5636 |

Explorer: https://explorer-test.avax.network/c-chain

## Live demo
[https://gridshare-eight.vercel.app/]

## Tech stack
Solidity 0.8.20, OpenZeppelin, Remix, Avalanche C-Chain (Fuji), ethers.js v6, Core Wallet, Vercel

## Limitations (hackathon scope)
- Meter readings are **simulated**. Production would use a smart-meter oracle.
- The AI matcher is rule-based scoring running in the frontend.
- CO₂ savings use a fixed emission factor, so it is an estimate.
- MockUSDC is a test token that anyone can mint.

## Roadmap
Oracle-verified meter data, LLM-based matching and forecasting, real stablecoin settlement, and dispute resolution.

## Team
[Qazi Arsalan], GDGoC GIKI BASECAMP 2026
