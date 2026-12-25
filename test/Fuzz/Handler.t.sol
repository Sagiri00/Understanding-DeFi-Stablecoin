// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";
import {DSCEngine} from "src/DSCEngine.sol";
import {DeployDSC} from "script/DeployDSC.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {MockV3Aggregator} from "test/Mocks/MockV3Aggregator.sol";

contract Handler is Test {
    DecentralizedStableCoin dsc;
    DSCEngine engine;
    HelperConfig public config;
    DeployDSC public deployer;
    ERC20Mock weth;
    ERC20Mock wbtc;

    uint256 MAX_DEPOSIT = type(uint96).max;
    uint256 public Mintcalled;
    address[] previousEntries;
    MockV3Aggregator public ethUsdPriceFeeds;
    MockV3Aggregator public btcUsdPriceFeeds;

    constructor(DSCEngine _engine, DecentralizedStableCoin _dsc) {
        engine = _engine;
        dsc = _dsc;

        address[] memory collateralToken = engine.getCollateralToken();
        weth = ERC20Mock(collateralToken[0]);
        wbtc = ERC20Mock(collateralToken[1]);

        ethUsdPriceFeeds = MockV3Aggregator(engine.getCollateralTokenPriceFeed(address(weth)));
        btcUsdPriceFeeds = MockV3Aggregator(engine.getCollateralTokenPriceFeed(address(wbtc)));
    }

    // step by step

    // Deposit Collateral
    function mintDSC(uint256 amount, uint256 addressSeed) public {
        // amount = bound(amount, 1, MAX_DEPOSIT);
        if (previousEntries.length == 0) {
            return;
        }
        address sender = previousEntries[addressSeed % previousEntries.length];
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = engine.getAccountInfo(sender);
        int256 maxDscToMint = (int256(collateralValueInUsd) / 2) - int256(totalDscMinted);
        if (maxDscToMint <= 0) {
            return;
        }
        amount = bound(amount, 1, uint256(maxDscToMint));
        if (amount == 0) {
            return;
        }

        vm.startPrank(sender);
        engine.mintDsc(amount);
        vm.stopPrank();
        Mintcalled++;
    }

    function depositCollateral(uint256 collateralSeed, uint256 amountCollateral) public {
        ERC20Mock collateral = getCollateralFromSeed(collateralSeed);
        amountCollateral = bound(amountCollateral, 1, MAX_DEPOSIT);

        vm.startPrank(msg.sender);
        collateral.mint(msg.sender, amountCollateral);
        collateral.approve(address(engine), amountCollateral);
        engine.depositCollateral(address(collateral), amountCollateral);
        vm.stopPrank();
        previousEntries.push(msg.sender);
    }

    function redeemCollateral(uint256 collateralSeed, uint256 amountCollateral) public {
        ERC20Mock collateral = getCollateralFromSeed(collateralSeed);
        uint256 maxAmountToRedeem = engine.getCollateralBalanceOfUser(msg.sender, address(collateral));
        amountCollateral = bound(amountCollateral, 0, maxAmountToRedeem);
        if (maxAmountToRedeem == 0) {
            return;
        }
        if (amountCollateral == 0) {
            return;
        }
        vm.startPrank(msg.sender); // <-- make sure this is here
        engine.redeemCollateral(address(collateral), amountCollateral);
        vm.stopPrank();
    }

    // /**
    //  * Updates the ETH/USD collateral price used by the price feed.
    //  * @param newPrice The new ETH/USD price to set.
    //  */
    //// @notice This function is used to update the price of the collateral in the price feed. It takes a new price as input and updates the price feed accordingly. The new price is bounded to ensure it is within a valid range.
    //// @notice This function can be used to simulate changes in the collateral price during testing, allowing for testing of scenarios where the collateral value fluctuates. Additionally, it is important to note that this function should only be used in a testing environment and not in production, as it allows for arbitrary changes to the collateral price.
    // function updateCollateralPrice(int96 newPrice) public {
    //     int256 newPriceInt = bound(
    //         int256(newPrice),
    //         1,
    //         int256(uint256(type(uint96).max))
    //     );
    //     ethUsdPriceFeeds.updateAnswer(newPriceInt);
    // }

    function getCollateralFromSeed(uint256 collateralSeeds) private view returns (ERC20Mock) {
        if (collateralSeeds % 2 == 0) {
            return weth;
        }
        return wbtc;
    }
}
