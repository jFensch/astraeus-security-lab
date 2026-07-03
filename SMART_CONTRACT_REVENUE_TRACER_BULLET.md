# Smart Contract Revenue Tracer Bullet

Date: 2026-07-03T14:59:32Z
Card: `t_c40b34cb`
Goal: first credible AI-assisted smart-contract-security revenue loop.

## Verdict

Selected first target: **SunWeb3Sec DeFiVulnLabs `src/test/Reentrancy.sol`**.

Why this target:

- It is locally reproducible with Foundry in a container.
- It requires no mainnet interaction, no private keys, and no public-contract scanning.
- It demonstrates the full loop in miniature: exploit reproduction, invariant explanation, harness patch, verification receipt.
- It is safer and smaller than starting with the CyberArk BadgerDAO reconstruction, while still building directly toward the portfolio workflow.

CyberArk BadgerDAO remains the stronger portfolio-grade follow-up target after the loop is proven once locally.

## Source receipts

- Source repo: https://github.com/SunWeb3Sec/DeFiVulnLabs
- Cloned commit: `f61f6ee5c3f89eb7685030647f8df19997596f8b`
- README states every vulnerability test uses Foundry and gives a Reentrancy command shape: `forge test --contracts ./src/test/Reentrancy.sol -vvvv`.
- Local Foundry was not installed on host, so verification used Podman.
- Foundry container: `ghcr.io/foundry-rs/foundry:latest`
- Container image id: `186542c36fbcb76ba9e7cbf6711dfed201218f40e762b77a6a2240f8aa6afadb`
- Forge version from container: `forge Version: 1.7.1`

## Reproduction command

From `/tmp/astraeus-revenue-probe/DeFiVulnLabs`:

```bash
git submodule update --init --recursive
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge test --match-path ./src/test/Reentrancy.sol -vvvv'
```

Note: `--user 0` was required because the foundry image defaults to a non-host UID and could not write `/work/out` on the bind mount.

## Initial run receipt

Output summary from `/tmp/astraeus-revenue-probe/reentrancy_forge_output.txt`:

```text
forge_exit_code=1
Ran 2 tests for src/test/Reentrancy.sol:ContractTest
[PASS] testReentrancy() (gas: 92705)
[FAIL: send failed] test_RevertRemediated() (gas: 79821)
Suite result: FAILED. 1 passed; 1 failed; 0 skipped
Encountered a total of 1 failing tests, 1 tests succeeded
```

Interpretation:

- `testReentrancy()` reproduces the exploit path.
- The trace shows recursive withdrawals until `EtherStore` balance reaches `0` and the attack contract reaches `7 ether`.
- The remediated contract blocks reentry, but the upstream test did not declare the expected revert, so the suite exits nonzero.

## Invariant

A vault withdrawal must not allow an external receiver to reenter before the sender's balance is reduced.

Broken contract:

```text
external call sends ETH first
  -> attacker receive() reenters withdrawFunds()
  -> balance is still high enough
  -> repeated withdrawals drain vault
  -> balance update happens too late
```

Remediated contract:

```text
nonReentrant lock + effects-before-interactions
  -> sender balance is reduced before external call
  -> reentrant withdrawal hits the lock and reverts
  -> transaction rolls back
  -> vault funds remain intact
```

## Harness patch

Patch file: `/home/jfensch/astraeus/docs/research/smart-contract-revenue/reentrancy_test_harness.patch`

Patch SHA256:

```text
17275d990ad43a1cfa85b8b606d41288bdd63ea0e9a62ff39c6a8c4c1d3f3eb7
```

Patch intent:

- Assert the vulnerable store is actually drained.
- Assert the attacker balance increases to `7 ether`.
- Mark the remediated attack path as an expected revert.
- Assert remediated store and attacker balances remain unchanged after rollback.

## Patched verification receipt

Output summary from `/tmp/astraeus-revenue-probe/reentrancy_patched_forge_output.txt`:

```text
forge_exit_code=0
Ran 2 tests for src/test/Reentrancy.sol:ContractTest
[PASS] testReentrancy() (gas: 97357)
[PASS] test_RevertRemediated() (gas: 88694)
Suite result: ok. 2 passed; 0 failed; 0 skipped
```

This proves the local loop works:

```text
reproduce exploit -> explain invariant -> patch harness expectations -> verify green
```

## Next concrete slice

Portfolio write-up drafted:

- `/home/jfensch/astraeus/docs/research/smart-contract-revenue/reentrancy-portfolio-writeup.md`

Next actions:

1. Commit the local receipt set.
2. Create a minimal public repo or blog page from the write-up.
3. Graduate to the CyberArk BadgerDAO uninitialized-contract PoC as the first real-world reconstruction.

## Safety rails

- Local educational reproduction only.
- No deployed contract interaction.
- No private keys.
- No live scanning.
- No publication that implies unauthorized exploitation.
