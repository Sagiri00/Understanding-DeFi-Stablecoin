// SPDX-License-Identifier: MIT

// This is considered an Exogenous, Decentralized, Anchored (pegged), Crypto Collateralized low volitility coin

// Layout of Contract:
// version
// imports
// interfaces, libraries, contracts
// errors
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

pragma solidity 0.8.24;

import {ERC20Burnable, ERC20} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/*
    @title: DecentralizedStablecoin
    @ Author: Shubham
    Collateral: Exogeneous(ETH & BTC)
    Minting: Algorithmic
    Relative Stability: Pegged by USD

    This is the contract meant to be governed by DCSEngine. This Contract is just the implementation of ERC20 in Our Stablecoin system.

*/
contract DecentralizedStableCoin is ERC20Burnable, Ownable {
    constructor() ERC20("DecentralizedStablecoin", "DSC") Ownable(msg.sender) {}

    /* Custom Errors */
    error DecentralizedStableCoin__MustBeMoreThanZero();
    error DecentralizedStableCoin__BalanceMustBeMoreThanAmount();
    error DecentralizedStableCoin__AddressMustNotBeZero();

    function burn(uint256 _amount) public override onlyOwner {
        uint256 balance = balanceOf(msg.sender);
        if (_amount <= 0) {
            revert DecentralizedStableCoin__MustBeMoreThanZero();
        }
        if (balance < _amount) {
            revert DecentralizedStableCoin__BalanceMustBeMoreThanAmount();
        }
        super.burn(_amount);
    }

    function mint(address _to, uint256 _amount) external onlyOwner returns (bool) {
        if (_to == address(0)) {
            revert DecentralizedStableCoin__AddressMustNotBeZero();
        }
        if (_amount == 0) {
            revert DecentralizedStableCoin__MustBeMoreThanZero();
        }
        _mint(_to, _amount);
        return true;
    }
}
