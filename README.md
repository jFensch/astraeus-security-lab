# Smart-contract security portfolio

This directory is the proof-of-work bundle for the first practical revenue thread: AI-assisted smart-contract security work.

The rule is simple:

```text
reproduce exploit -> write/strengthen failing test -> explain invariant -> patch or reconstruct -> verify -> publish receipts
```

No private keys. No live exploitation. No deployed-contract scanning. These artifacts are local educational reproductions of public, disclosed targets.

Contact for audit-support work, reproduction harnesses, and patch-verification requests:

```text
astraeusdotdev@gmail.com
```

## Current artifacts

| # | Artifact | Target | Proof | Status |
|---|---|---|---|---|
| 1 | [`reentrancy-portfolio-writeup.md`](./reentrancy-portfolio-writeup.md) | SunWeb3Sec DeFiVulnLabs `Reentrancy.sol` | Foundry harness asserts vault drained in vulnerable case and retained in remediated case | Green local Foundry receipt |
| 2 | [`badgerdao-portfolio-writeup.md`](./badgerdao-portfolio-writeup.md) | CyberArk BadgerDAO `WarRoomGatedProxy` uninitialized contract PoC | Local reconstruction proves attacker-controlled initializer reaches privileged delegatecall and SELFDESTRUCT timing has to be checked after transaction boundary | Green local Foundry receipt |

## Artifact 1: Reentrancy lab

Source:

```text
https://github.com/SunWeb3Sec/DeFiVulnLabs
commit f61f6ee5c3f89eb7685030647f8df19997596f8b
```

Files:

```text
docs/research/smart-contract-revenue/reentrancy-portfolio-writeup.md
docs/research/smart-contract-revenue/reentrancy_test_harness.patch
docs/research/smart-contract-revenue/SMART_CONTRACT_REVENUE_TRACER_BULLET.md
```

Invariant:

```text
A vault withdrawal must not let an external receiver reenter while the receiver's recorded balance still authorizes another withdrawal.
```

Verification receipt from the write-up:

```text
forge_exit_code=0
Ran 2 tests for src/test/Reentrancy.sol:ContractTest
[PASS] testReentrancy()
[PASS] test_RevertRemediated()
Suite result: ok. 2 passed; 0 failed; 0 skipped
```

Hashes:

```text
910c019ac29778868e784ab5e4ba71adeccab168e8cf65912a527ae2ce2fb766  reentrancy-portfolio-writeup.md
17275d990ad43a1cfa85b8b606d41288bdd63ea0e9a62ff39c6a8c4c1d3f3eb7  reentrancy_test_harness.patch
b1dedebe89a9ef00b2d5e1e96a7b9ec2bc99e5efb266d9f84f8bf2d6deea5e9c  SMART_CONTRACT_REVENUE_TRACER_BULLET.md
```

WORM receipt:

```text
/home/jfensch/.hermes/worm/worm_015109.json
seq: 15109
card_id: revenue-reentrancy-portfolio-writeup
hash: 489a896471f45d15
file_sha256: af6bab9892ad3bc3c9c06a4749d891d15c0d00a54036c915568c2fdee7aa7842
```

## Artifact 2: BadgerDAO uninitialized proxy

Sources:

```text
CyberArk article:
https://www.cyberark.com/resources/threat-research-blog/how-to-write-a-poc-for-an-uninitialized-smart-contract-vulnerability-in-badgerdao-using-foundry

PoC repo:
https://github.com/cyberark/badgerdao-uninitialized
commit 193bade0732958936a7dd6c6873381aac00ce295
```

Files:

```text
docs/research/smart-contract-revenue/badgerdao-portfolio-writeup.md
docs/research/smart-contract-revenue/BADGERDAO_UNINITIALIZED_TARGET_RECEIPT.md
docs/research/smart-contract-revenue/badgerdao-local-reconstruction.t.sol
```

Invariant:

```text
A contract with a privileged arbitrary delegatecall path must not let an untrusted account initialize itself into the role that can reach that path.
```

Verification receipt from the write-up:

```text
badger_article_verify_exit_code=0
[PASS] testSecondInitializeReverts()
[PASS] testTargetCodeRemovedAfterSetupTransaction()
Ran 2 test suites: 2 tests passed, 0 failed, 0 skipped
```

Hashes:

```text
2a9e75ce35324207ecf1bffebc0de7dbc46383b7d05063275145274c34678202  badgerdao-portfolio-writeup.md
4c2c560fba889b182d724cc051e4529e46302875e5093119648ae9cf46f243e6  BADGERDAO_UNINITIALIZED_TARGET_RECEIPT.md
57f50e135c7d0cb619d678317854b24621e7c55bb22557e408efd692dfaf09c2  badgerdao-local-reconstruction.t.sol
```

WORM receipt:

```text
/home/jfensch/.hermes/worm/worm_015140.json
seq: 15140
card_id: revenue-badgerdao-portfolio-writeup
hash: 1828cea36abd7239
file_sha256: 04670f2b0d2f37d88a12facc4e5a0411e0c66c33803a02c2a571b328e559db77
```

## Commands used

Both artifacts use the Foundry container instead of host Forge:

```bash
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge test --match-path <path> -vvvv'
```

For the BadgerDAO local reconstruction, the exact fresh verification command was:

```bash
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge clean && forge test --match-path test/LocalReconstruction.t.sol -vvvv'
```

`--user 0` is included because the Foundry image needs write access to the bind-mounted `/work/out` directory in this environment.

## What this proves commercially

This is not a claim of discovering new bugs. It is proof that the workflow exists and produces receipts:

```text
public source -> local reproduction -> invariant -> test harness -> verification output -> WORM receipt -> publishable write-up
```

That is enough for a first credible security portfolio page. The next revenue step is to publish this bundle and use it as the proof-of-work link for audit-contest profiles, bounty applications, and outbound conversations.

## Next target candidates

The next artifact should move from reconstruction to remediation quality:

1. Find a disclosed small bug where the vulnerable and fixed code are both available.
2. Write the failing test against the vulnerable version.
3. Apply the patch or explain the upstream patch.
4. Run red-green verification.
5. Add the third write-up to this index with hashes and receipts.
