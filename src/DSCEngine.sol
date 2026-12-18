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

import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/interfaces/IERC20.sol";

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
contract DSCEngine is ReentrancyGuard {
    //////////////////
    // ERRORS       //
    //////////////////
    error DSCEngine__AmountShouldNotBeZero();
    error DSCEngine__TokenAddressLengthAndPriceFeedAddressLengthMustBeSame();
    error DSCEngine__tokenNotAllowed();
    error DSCEngine__TransferFailed();

    //////////////////////////
    // STATE VARIABLES      //
    //////////////////////////
    mapping(address token => address priceFeed) private s_priceFeed; //tokenToPriceFeed
    mapping(address user => mapping(address token => uint256 amount)) private s_collateralDeposited;

    DecentralizedStableCoin private immutable i_Dsc;

    //////////////////
    // EVENTS       //
    //////////////////
    event collateralDeposited(address indexed user, address indexed amount, uint256 indexed amounts);

    //////////////////
    // MODIFIERS    //
    //////////////////
    modifier moreThanZero(uint256 amount) {
        if (amount == 0) {
            revert DSCEngine__AmountShouldNotBeZero();
        }
        _;
    }

    modifier tokenAllowed(address token) {
        if (s_priceFeed[token] == address(0)) {
            revert DSCEngine__tokenNotAllowed();
        }
        _;
    }

    //////////////////
    // FUNCTIONS    //
    //////////////////
    constructor(address[] memory tokenAddress, address[] memory priceFeedAddresses, address dscAddress) {
        if (tokenAddress.length != priceFeedAddresses.length) {
            revert DSCEngine__TokenAddressLengthAndPriceFeedAddressLengthMustBeSame();
        }

        for (uint256 i = 0; i < tokenAddress.length; i++) {
            s_priceFeed[tokenAddress[i]] = priceFeedAddresses[i];
        }
        i_Dsc = DecentralizedStableCoin(dscAddress);
    }

    //////////////////////////
    // EXTERNAL FUNCTIONS   //
    //////////////////////////

    function depositCollateralAndMintDsc() external {}

    /**
     * @notice follows CEI Pattern
     * @param tokenCollateralAddress the address of the token which will be deposited as collateral.
     * @param amountCollateral the amount of collateral to be deposit.
     */

    function depositCollateral(address tokenCollateralAddress, uint256 amountCollateral)
        external
        moreThanZero(amountCollateral)
        tokenAllowed(tokenCollateralAddress)
        nonReentrant
    {
        s_collateralDeposited[msg.sender][tokenCollateralAddress] += amountCollateral;
        emit collateralDeposited(msg.sender, tokenCollateralAddress, amountCollateral);

        (bool success) = IERC20(tokenCollateralAddress).transferFrom(msg.sender, address(this), amountCollateral);
        if (!success) {
            revert DSCEngine__TransferFailed();
        }
    }

    function redeemCollateralForDsc() external {}

    function redeemCollateral() external {}

    function mintDsc() external {}

    function brunDSC() external {}

    function liquidate() external {}

    function getHealthFactor() external view {}
}
