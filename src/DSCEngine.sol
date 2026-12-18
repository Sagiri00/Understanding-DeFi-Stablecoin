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

/**
 * @title DSCEngine
 * @author Shubham
 * @notice This system is designed to be as minimal as possible and remembered our token is pegged as 1 token == $1.
 *
 * This stablecoin has properties
 * - Exogeneous
 * - Algorithmic
 * - Dollar Pegged
 *
 * It is similar to DAI, if DAI had no governance, no fees and was only backed by WETH and WBTC.
 *
 * Our DSC system should always be "Overcollateralized". At no point, should the value of all collateral <= the $ backed value of all DSC.
 *
 * @notice This contract is the core of the whole system. It handles all the logic of Mining and redeeming DSC, as well as depositing and withdrawing collateral
 * @notice This contract is Loosly based on MakerDAO DSS (DAI) system.
 */
contract DSCEngine {
    //////////////////
    // ERRORS       //
    //////////////////

    //////////////////
    // MODIFIERS    //
    //////////////////

    //////////////////////////
    // EXTERNAL FUNCTIONS   //
    //////////////////////////

    function depositCollateralAndMintDsc() external {}

    function depositCollateral() external {}

    function redeemCollateralForDsc() external {}

    function redeemCollateral() external {}

    function mintDsc() external {}

    function brunDSC() external {}

    function liquidate() external {}

    function getHealthFactor() external view {}
}
