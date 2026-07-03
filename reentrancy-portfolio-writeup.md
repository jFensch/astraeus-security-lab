# Reentrancy exploit, reproduced with Foundry

This is the first revenue tracer bullet for AI-assisted smart-contract security work.

Scope is deliberately small: local educational reproduction only. No mainnet calls. No private keys. No scanning deployed contracts.

## What broke

`EtherStore.withdrawFunds()` sends ETH before it updates the caller's balance.

That ordering is the bug.

```solidity
require(balances[msg.sender] >= _weiToWithdraw);
(bool send, ) = msg.sender.call{value: _weiToWithdraw}("");
require(send, "send failed");

if (balances[msg.sender] >= _weiToWithdraw) {
    balances[msg.sender] -= _weiToWithdraw;
}
```

The attacker receives ETH, runs its `receive()` hook, and calls back into `withdrawFunds()` before the original balance is reduced.

## The invariant

A vault withdrawal must not let an external receiver reenter while the receiver's recorded balance still authorizes another withdrawal.

In plain backend terms: do not call untrusted code before committing the state transition that makes the call safe.

## Attack flow

```text
Attacker.Attack()
  -> deposit 1 ETH into EtherStore
  -> withdraw 1 ETH
       -> EtherStore sends ETH to attacker
       -> attacker receive() runs
            -> EtherStore still says attacker has 1 ETH
            -> attacker withdraws again
                 -> repeat until vault balance is 0
```

Observed trace from the local run:

```text
EtherStore balance:        5 ether
Attacker deposits:         1 ether
EtherStore balance:        6 ether
Recursive withdrawals:     1 ether each
Final EtherStore balance:  0
Final attacker balance:    7 ether
```

The attacker starts with 2 ETH, deposits 1 ETH, then drains the 6 ETH sitting in the vault. Final attacker balance: 7 ETH.

## The fix pattern

The remediated contract uses two protections:

1. a non-reentrancy lock
2. effects before interactions

```solidity
function withdrawFunds(uint256 _weiToWithdraw) public nonReentrant {
    require(balances[msg.sender] >= _weiToWithdraw);
    balances[msg.sender] -= _weiToWithdraw;
    (bool send, ) = msg.sender.call{value: _weiToWithdraw}("");
    require(send, "send failed");
}
```

The nested call hits the lock and reverts. Because the external send reverts, the whole transaction rolls back, leaving the remediated vault balance unchanged.

## Harness patch

The upstream lab already had a vulnerable contract and a remediated contract, but the test harness did not assert the economic outcome clearly enough for a portfolio receipt. I added four checks:

```diff
 function testReentrancy() public {
     attack.Attack();
+    assertEq(address(store).balance, 0, "vulnerable store drained");
+    assertEq(address(attack).balance, 7 ether, "attacker captured store funds");
 }
 
 function test_RevertRemediated() public {
+    vm.expectRevert("send failed");
     attackRemediated.Attack();
+    assertEq(address(storeRemediated).balance, 5 ether, "remediated store retains funds");
+    assertEq(address(attackRemediated).balance, 2 ether, "attacker balance unchanged");
 }
```

Patch file:

```text
/home/jfensch/astraeus/docs/research/smart-contract-revenue/reentrancy_test_harness.patch
```

Patch SHA256:

```text
17275d990ad43a1cfa85b8b606d41288bdd63ea0e9a62ff39c6a8c4c1d3f3eb7
```

## Reproduce it

Source:

```text
https://github.com/SunWeb3Sec/DeFiVulnLabs
commit f61f6ee5c3f89eb7685030647f8df19997596f8b
```

Foundry was not installed on this host, so I ran Forge through Podman:

```bash
git clone https://github.com/SunWeb3Sec/DeFiVulnLabs.git
cd DeFiVulnLabs
git checkout f61f6ee5c3f89eb7685030647f8df19997596f8b
git submodule update --init --recursive

podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge test --match-path ./src/test/Reentrancy.sol -vvvv'
```

`--user 0` avoids a container UID mismatch that prevented the Foundry image from writing `/work/out` on the bind mount.

Official Foundry docs used for the command shape:

- `forge test` runs project tests: https://www.getfoundry.sh/reference/forge/test
- `--match-path <GLOB>` filters tests by source path: https://www.getfoundry.sh/reference/forge/test
- `-vvvv` prints execution traces for all tests: https://www.getfoundry.sh/forge/testing
- `vm.expectRevert()` declares an expected revert: https://www.getfoundry.sh/forge/testing

## Receipts

Environment:

```text
Foundry container: ghcr.io/foundry-rs/foundry:latest
Container image id: 186542c36fbcb76ba9e7cbf6711dfed201218f40e762b77a6a2240f8aa6afadb
Forge version: 1.7.1
```

Initial upstream run:

```text
forge_exit_code=1
Ran 2 tests for src/test/Reentrancy.sol:ContractTest
[PASS] testReentrancy() (gas: 92705)
[FAIL: send failed] test_RevertRemediated() (gas: 79821)
Suite result: FAILED. 1 passed; 1 failed; 0 skipped
```

Patched harness run:

```text
forge_exit_code=0
Ran 2 tests for src/test/Reentrancy.sol:ContractTest
[PASS] testReentrancy() (gas: 97357)
[PASS] test_RevertRemediated() (gas: 88694)
Suite result: ok. 2 passed; 0 failed; 0 skipped
```

The important part is not that a reentrancy toy exists. The important part is the workflow:

```text
source -> reproduce -> isolate invariant -> patch test harness -> verify -> preserve receipts
```

That loop is the revenue engine. Repeat it against progressively more realistic targets, and the work becomes a portfolio.

## Next target

Move from this lab case to a real-world reconstruction:

```text
CyberArk BadgerDAO uninitialized smart contract PoC using Foundry
https://www.cyberark.com/resources/threat-research-blog/how-to-write-a-poc-for-an-uninitialized-smart-contract-vulnerability-in-badgerdao-using-foundry
```

Acceptance bar for the next write-up:

- clone or reconstruct the vulnerable target
- write the failing exploit test
- explain the violated invariant
- patch or demonstrate the remediation
- verify with exact command output
- publish the receipt trail
