// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

// HAVE OUR INVARIENTS AKA PROPERTIES

// What are our Invarients ?

// 1 Total supply of DSC should be always less than total value of Collateral
// 2. Getter view functions should never rever <-- evergreen invarient

import {Test, console} from "forge-std/Test.sol";
import {StdInvariant} from "forge-std/StdInvariant.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";
import {DSCEngine} from "src/DSCEngine.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {DeployDSC} from "script/DeployDSC.s.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Handler} from "./Handler.t.sol";

contract InvariantesTest is StdInvariant, Test {
    DecentralizedStableCoin dsc;
    DSCEngine engine;
    HelperConfig config;
    DeployDSC deployer;
    address weth;
    address wbtc;
    Handler handler;

    function setUp() external {
        deployer = new DeployDSC();
        (dsc, engine, config) = deployer.run();
        (,, weth, wbtc,) = config.activeNetworkConfig();
        // targetContract(address(engine));
        handler = new Handler(engine, dsc);
        targetContract(address(handler));
    }

    function invariant_protocolMustHaveMoreCollateralThanDSC() public view {
        // get the value of all collateral in the protocol
        // compare it to all the debts

        uint256 totalSupply = dsc.totalSupply();
        uint256 totalWethDeposited = IERC20(weth).balanceOf(address(engine));
        uint256 totalBtcDeposited = IERC20(wbtc).balanceOf(address(engine));

        uint256 wethValue = engine.getUsdValue(weth, totalWethDeposited);
        uint256 wbtcValue = engine.getUsdValue(wbtc, totalBtcDeposited);

        console.log("weth value: ", wethValue);
        console.log("wbtc value: ", wbtcValue);
        console.log("TotalSupply value: ", totalSupply);
        console.log("Mint Called: ", handler.Mintcalled());

        assert(wethValue + wbtcValue >= totalSupply);
    }

    function invariant_getterFunction() public view {
        engine.getAccountCollateralValue(address(this));
        engine.getAccountInfo(address(this));
        engine.getCollateralBalanceOfUser(address(this), weth);
        engine.getCollateralToken();
        engine.getHealthFactor(address(this));
        engine.getTokenAmountFromUsd(weth, 1 ether);
        engine.getUsdValue(weth, 1 ether);
        engine._healthFactor(address(this));
    }
}
