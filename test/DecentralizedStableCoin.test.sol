// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";

contract DecentralizedStableCoinTest is Test {
    DecentralizedStableCoin public decentralizedStableCoin;
    address bob = makeAddr("bob");
    uint256 amount = 1 ether;
    uint256 burn_amount = 0;

    function setUp() external {
        vm.prank(bob);
        decentralizedStableCoin = new DecentralizedStableCoin();
    }

    function testBurnAmountBalanceZero() public {
        vm.prank(bob);
        vm.expectRevert(DecentralizedStableCoin.DecentralizedStableCoin__BalanceMustBeMoreThanAmount.selector);
        decentralizedStableCoin.burn(amount);
    }

    function testBurnAmountZero() public {
        vm.prank(bob);
        vm.deal(bob, 0.1 ether);
        vm.expectRevert(DecentralizedStableCoin.DecentralizedStableCoin__MustBeMoreThanZero.selector);
        decentralizedStableCoin.burn(burn_amount);
    }

    function testBurnWorks() public {
        vm.startPrank(address(bob));
        vm.deal(address(bob), 10 ether);
        decentralizedStableCoin.mint(bob, amount);

        console.log("Balance of Contract before burn:", (bob).balance);
        decentralizedStableCoin.burn(amount);
        vm.stopPrank();
        console.log("Balance of Contract: ", (bob).balance);
    }

    function testMint() public {
        vm.prank(bob);
        vm.deal(bob, 10 ether);
        decentralizedStableCoin.mint(bob, amount);
    }

    function testMintAmountZero() public {
        vm.prank(bob);
        vm.deal(bob, 0.1 ether);
        vm.expectRevert(DecentralizedStableCoin.DecentralizedStableCoin__MustBeMoreThanZero.selector);
        decentralizedStableCoin.mint(bob, burn_amount);

        // console.log("Balance of Bob: ", decentralizedStableCoin.balanceOf(bob));
        // console.log("Amount: ", amount);
    }

    function testMintAddressZero() public {
        vm.prank(bob);
        vm.expectRevert(DecentralizedStableCoin.DecentralizedStableCoin__AddressMustNotBeZero.selector);
        decentralizedStableCoin.mint(address(0), amount);

        console.log("Balance of Contract: ", (address(this).balance));
        console.log("Amount: ", amount);
    }
}
