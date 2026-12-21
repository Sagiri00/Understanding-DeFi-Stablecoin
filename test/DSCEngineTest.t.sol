// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {DSCEngine} from "src/DSCEngine.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";
import {DeployDSC} from "script/DeployDSC.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DSCEngineTest is Test {
    DSCEngine public engine;
    DeployDSC public deployer;
    DecentralizedStableCoin public dsc;
    HelperConfig public config;
    address ethUsdPriceFeed;
    address weth;

    address public USER = makeAddr("user");
    uint256 public constant AMOUNT_COLLATERAL = 1 ether;
    uint256 public constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        deployer = new DeployDSC();
        (dsc, engine, config) = deployer.run();
        (ethUsdPriceFeed,, weth,,) = config.activeNetworkConfig();

        ERC20Mock(weth).mint(address(weth), STARTING_BALANCE);
    }

    //////////////////
    // Price Test   //
    //////////////////

    function testGetUsdPriceFeed() public view {
        uint256 usdAmount = 15e18;
        uint256 expectedAmount = 30000e18;
        uint256 actualUsd = engine.getUsdValue(weth, usdAmount);
        assertEq(expectedAmount, actualUsd);
    }

    /////////////////////////////
    // Deposit Collateral Test //
    /////////////////////////////

    function testRevertIfCollateralZero() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), AMOUNT_COLLATERAL);

        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.depositCollateral(weth, 0);
    }

    function testInvalidToken() public {
        address ads = address(0);
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__tokenNotAllowed.selector);
        engine.depositCollateral(address(ads), 1);
    }

    function testDepositCollateralSuccessful() public {
        ERC20Mock(weth).mint(USER, AMOUNT_COLLATERAL);
        vm.startPrank(USER);
        vm.deal(USER, AMOUNT_COLLATERAL);
        ERC20Mock(weth).approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateral(address(weth), 1 ether);

        console.log("Balance of User: ", address(USER).balance);
        console.log("Balance of Contract: ", address(this).balance);
        console.log("Balance of engine: ", address(engine).balance);
        console.log("WETH balance of User:", ERC20Mock(weth).balanceOf(USER));
        console.log("WETH balance of Engine:", ERC20Mock(weth).balanceOf(address(engine)));
        assertEq(ERC20Mock(weth).balanceOf(address(engine)), 1 ether);
    }

    function testDepositCollateralUnsuccessful() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), AMOUNT_COLLATERAL);

        vm.mockCall(
            weth,
            abi.encodeWithSelector(IERC20.transferFrom.selector, USER, address(engine), AMOUNT_COLLATERAL),
            abi.encode(false)
        );
        vm.expectRevert(DSCEngine.DSCEngine__TransferFailed.selector);
        engine.depositCollateral(address(weth), AMOUNT_COLLATERAL);
    }

    function testMintWithGoodHeathFactor() public {
        vm.startPrank(USER);
        vm.deal(USER, 100 ether);
        ERC20Mock(weth).mint(USER, STARTING_BALANCE);
        console.log("Balance of User:", USER.balance);

        ERC20Mock(weth).approve(address(engine), STARTING_BALANCE + 1);
        engine.depositCollateral(address(weth), STARTING_BALANCE);
        engine.mintDsc(1 ether);
        vm.stopPrank();
    }
}
