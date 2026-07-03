# BadgerDAO uninitialized contract reconstruction receipt

Date: 2026-07-03
Status: local reconstruction green; live fork not run.

## Target

Next real-world target: CyberArk's BadgerDAO WarRoomGatedProxy uninitialized-contract PoC.

Sources:

- CyberArk article: https://www.cyberark.com/resources/threat-research-blog/how-to-write-a-poc-for-an-uninitialized-smart-contract-vulnerability-in-badgerdao-using-foundry
- PoC repo: https://github.com/cyberark/badgerdao-uninitialized
- Target address named by the article and repo: `0x16EaA9f54ACD904cA22873DB2c1E39e76b128Be9`
- Cloned PoC commit: `193bade0732958936a7dd6c6873381aac00ce295`
- `forge-std` submodule: `83c6e5b7bbbc865a83ed636ad32a8b7f2fc9185e`
- `ds-test` nested submodule: `cd98eff28324bfac652e63a239a60632a761790b`

Safety rail: I did not run a live mainnet fork. The original CyberArk PoC requires `--fork-url $ETH_RPC_URL`. This receipt keeps the next slice local by reconstructing the same control-flow class against a locally deployed copy of `WarRoomGatedProxy`.

## What the article says

CyberArk describes an uninitialized `WarRoomGatedProxy` contract that inherits OpenZeppelin `AccessControlUpgradeable`. The article says its `initialize(address,address[])` call can set the caller as the initial admin and approved account when the contract has not already been initialized.

The article then points to the dangerous primitive: approved accounts can call `call(address,uint256,bytes,uint256)`, which reaches `Executor.execute()`. If `operation == 1`, `execute()` performs `delegatecall` into the supplied target contract.

## Code facts from the cloned source

From `lib/WarRoomGatedProxy.sol` at the cloned commit:

```solidity
function initialize(address initialAdmin_, address[] memory initialAccounts_) external initializer {
    __AccessControl_init();

    _setupRole(DEFAULT_ADMIN_ROLE, initialAdmin_);

    for (uint256 i = 0; i < initialAccounts_.length; i++) {
        _setupRole(APPROVED_ACCOUNT_ROLE, initialAccounts_[i]);
    }
}
```

```solidity
function call(
    address to,
    uint256 value,
    bytes calldata data,
    uint256 operation
) external payable onlyApprovedAccount returns (bool success) {
    success = execute(to, value, data, operation, gasleft());
    emit Call(to, value, data, operation);
}
```

```solidity
if (operation == 0) success = executeCall(to, value, data, txGas);
else if (operation == 1) success = executeDelegateCall(to, data, txGas);
```

## Invariant

A contract with a privileged arbitrary delegatecall path must not let an untrusted account initialize itself into the role that can reach that path.

Backend translation: do not leave a production admin bootstrap endpoint open after deployment, especially if that admin can invoke arbitrary code inside the service's own privilege context.

## Attack shape

```text
uninitialized WarRoomGatedProxy
  -> attacker calls initialize(attacker, [attacker])
  -> attacker now has DEFAULT_ADMIN_ROLE and APPROVED_ACCOUNT_ROLE
  -> attacker deploys a contract with attack() { selfdestruct(...) }
  -> attacker calls WarRoomGatedProxy.call(attackerContract, 0, attackCalldata, 1)
  -> operation 1 selects delegatecall
  -> malicious code executes in WarRoomGatedProxy's context
  -> pre-Cancun behavior can remove WarRoomGatedProxy code at transaction end
```

The exact mainnet-fork CyberArk proof checks contract existence before and after the exploit. This local reconstruction checks the same role acquisition and delegatecall/selfdestruct path without using an RPC endpoint.

## Local reconstruction artifact

Test artifact copied into this repo:

```text
/home/jfensch/astraeus/docs/research/smart-contract-revenue/badgerdao-local-reconstruction.t.sol
```

Scratch execution path:

```text
/tmp/astraeus-revenue-probe/badgerdao-uninitialized/test/LocalReconstruction.t.sol
```

The local reconstruction has two tests:

1. `testSecondInitializeReverts()` proves the initializer guard flips after the first initialization.
2. `testTargetCodeRemovedAfterSetupTransaction()` proves the local uninitialized target can be initialized by the test contract, granted both roles, driven through `call(..., operation=1)`, and have its code removed after delegatecall selfdestruct at transaction end.

## Commands run

```bash
git clone --depth 1 https://github.com/cyberark/badgerdao-uninitialized.git \
  /tmp/astraeus-revenue-probe/badgerdao-uninitialized
cd /tmp/astraeus-revenue-probe/badgerdao-uninitialized
git submodule update --init --recursive
```

Build:

```bash
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge --version && forge build'
```

No-fork upstream test, run intentionally to capture the dependency on forked chain state:

```bash
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge test -vvv'
```

Local reconstruction:

```bash
podman run --rm --user 0 \
  -v "$PWD:/work:Z" \
  -w /work \
  ghcr.io/foundry-rs/foundry:latest \
  'forge clean && forge test --match-path test/LocalReconstruction.t.sol -vvvv'
```

## Verification receipts

Build receipt from `/tmp/astraeus-revenue-probe/badger_build_output.txt`:

```text
forge Version: 1.7.1
Compiling 16 files with Solc 0.6.12
Compiler run successful with warnings
```

No-fork upstream test receipt from `/tmp/astraeus-revenue-probe/badger_test_no_fork_output.txt`:

```text
[FAIL: call to non-contract address 0x16EaA9f54ACD904cA22873DB2c1E39e76b128Be9] setUp()
Suite result: FAILED. 0 passed; 1 failed; 0 skipped
```

This is expected for the original PoC without `--fork-url`, because the address has no code on a fresh local Anvil-style test chain.

Local reconstruction receipt from `/tmp/astraeus-revenue-probe/badger_local_reconstruction_clean_output.txt`:

```text
local_reconstruction_clean_exit_code=0
[PASS] testSecondInitializeReverts() (gas: 1265766)
Suite result: ok. 1 passed; 0 failed; 0 skipped
[PASS] testTargetCodeRemovedAfterSetupTransaction() (gas: 5096)
Suite result: ok. 1 passed; 0 failed; 0 skipped
Ran 2 test suites in 6.08ms (986.54µs CPU time): 2 tests passed, 0 failed, 0 skipped (2 total tests)
```

Output SHA256:

```text
086c00caaf38f703b2287649a02c974ade1e3aa80fb0afb75a665fdd388b5e2c  /tmp/astraeus-revenue-probe/badger_local_reconstruction_clean_output.txt
```

## Important semantic note

When I first wrote the local reconstruction, I checked `extcodesize(target)` immediately after the delegatecall in the same test transaction. That failed: the target still had code at that point. Moving the exploit into `setUp()` and checking in the test function matched the CyberArk article's transaction-boundary point: SELFDESTRUCT registers the account for destruction at the end of the current transaction.

This is a useful portfolio point because it shows the invariant is not just "call selfdestruct and hope." The timing matters.

## Next concrete slice

Turn this from local reconstruction into the publishable second artifact:

1. Keep the no-mainnet local reconstruction as the safe default proof.
2. Add an optional forked receipt only if a read-only RPC endpoint is explicitly in scope.
3. Write the portfolio article with three receipts:
   - original CyberArk source receipt
   - no-fork failure receipt proving why the fork or local reconstruction matters
   - local green reconstruction receipt proving the invariant and exploit shape
