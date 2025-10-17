GitHub Copilot

# StackFund DAO — README

Project: On-chain crowdfunding DAO contract (Clarity)  
Location: c:\Users\USER\Desktop\STACKS\OCTOMBER\stackfund-dao

Overview
- A Clarity smart contract to create crowdfunding campaigns, accept backer funds, manage milestone submissions, let backers vote on milestones, release funds to campaign owners when milestones pass, and refund backers when a campaign fails.
- Main contract file: stackfund-dao.clar

Prerequisites
- Node.js (recommended v14+)
- npm
- Clarinet (Clarity toolchain) — install per official docs: https://github.com/hirosystems/clarinet
- (Optional) Visual Studio Code for development

Quick setup (Windows PowerShell)
```powershell
cd c:\Users\USER\Desktop\STACKS\OCTOMBER\stackfund-dao
npm install
# Ensure clarinet is available on PATH, then:
clarinet check     # compile/validate contracts
clarinet test      # run tests (if tests present)
```

Project structure
- stackfund-dao.clar — main contract
- tests/ — Clarinet tests (if present)
- package.json — npm scripts (if present)
- .gitignore

Contract summary (public functions)
- create-campaign(goal: uint, deadline: uint, milestones: uint) -> (ok uint)  
  Creates a campaign and returns its id.
- fund(id: uint, amount: uint) -> (ok bool)  
  Backer funds a campaign; amount must be passed and STX attached to the tx.
- submit-milestone(id: uint) -> (ok uint)  
  Owner submits the next milestone; creates vote entry for that milestone.
- vote(id: uint, milestone: uint, approve: bool) -> (ok bool)  
  Backer votes for/against a milestone. Prevents double voting per backer.
- release-funds(id: uint, milestone: uint, amount: uint) -> (ok (string|bool))  
  Owner calls to release funds for an approved milestone — transfers STX to owner.
- refund(id: uint) -> (ok bool)  
  Backer requests refund when campaign failed to meet goal (refund conditions in contract).

Storage overview
- define-map campaigns: maps campaign id -> campaign tuple (owner, goal, pledged, deadline, active, milestones, current-milestone)
- define-map backers: maps {id, backer} -> {amount, has-voted}
- define-map milestone-votes: maps {id, milestone} -> {yes, no, total, passed}
- define-data-var event records: campaign-created-event, funded-event, milestone-submitted-event, milestone-approved-event, milestone-rejected-event, refunded-event

Common workflows (example)
1. Create campaign:
   - call create-campaign(goal, deadline, milestones) => id
2. Backer funds campaign:
   - call fund(id, amount) and attach STX equal to amount
3. Owner submits milestone when ready:
   - call submit-milestone(id)
4. Backers vote:
   - call vote(id, milestone, true|false)
5. If milestone passes, owner calls release-funds(id, milestone, amount)
6. If campaign fails to meet goal by deadline, backers call refund(id) to retrieve their pledged amount

Notes & gotchas
- STX transfers: contract uses stx-transfer? and expects transactions to attach STX when funding. Ensure the client attaches STX matching the amount parameter.
- Block-height/time checks: the repository currently has a commented/placeholder block-height assertion. Re-add the correct block-height API for your Clarinet/Clarity version when enabling deadline enforcement.
- Trait/externals: if the contract implements external traits, ensure trait files are available in contracts/ or remove impl-trait lines.
- Always run clarinet check after edits to catch syntax/arity issues before testing or deployment.

Debugging & development tips
- Use clarinet check to get compile-time errors with file/line numbers.
- Use clarinet console to interactively call functions in a local test network.
- Wrap stx-transfer? calls with (is-ok ...) / asserts! to handle failures gracefully.

clarinet test
```
- Paste any remaining compiler/test output here if you want help fixing further errors.
