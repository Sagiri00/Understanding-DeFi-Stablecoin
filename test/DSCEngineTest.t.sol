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
    address btcUsdPriceFeed;
    address weth;

    address public USER = makeAddr("user");
    uint256 public constant AMOUNT_COLLATERAL = 1 ether;
    uint256 public constant STARTING_BALANCE = 10 ether;

    function setUp() external {
        deployer = new DeployDSC();
        (dsc, engine, config) = deployer.run();
        (ethUsdPriceFeed, btcUsdPriceFeed, weth,,) = config.activeNetworkConfig();

        ERC20Mock(weth).mint(address(weth), STARTING_BALANCE);
    }

    //////////////////////
    // Constructor Test //
    //////////////////////
    address[] public tokenAddresses;
    address[] public priceFeedAddresses;

    function testRevertIfTokenLengthDoesNotMatchPriceFeed() public {
        tokenAddresses.push(weth);
        priceFeedAddresses.push(ethUsdPriceFeed);
        priceFeedAddresses.push(btcUsdPriceFeed);

        vm.expectRevert(DSCEngine.DSCEngine__TokenAddressLengthAndPriceFeedAddressLengthMustBeSame.selector);
        new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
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

    function testGetTokenAmountFromUsd() public view {
        uint256 usdAmount = 100 ether;
        uint256 expectedWeth = 0.05 ether;
        uint256 actualWeth = engine.getTokenAmountFromUsd(weth, usdAmount);
        assertEq(expectedWeth, actualWeth);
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

    function testRevertWithUnapprovedToken() public {
        ERC20Mock newToken = new ERC20Mock();
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__tokenNotAllowed.selector);
        engine.depositCollateral(address(newToken), AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    modifier depositCollateral() {
        ERC20Mock(weth).mint(USER, STARTING_BALANCE);

        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), STARTING_BALANCE);
        engine.depositCollateral(address(weth), STARTING_BALANCE);
        vm.stopPrank();
        _;
    }

    function testCanDepositCollateralAndGetInfo() public depositCollateral {
        (uint256 totalDscMinted, uint256 collateralAmount) = engine.getAccountInfo(USER);
        uint256 expectedDscMinted = 0;
        uint256 expectedCollateralValue = engine.getTokenAmountFromUsd(weth, collateralAmount);

        assertEq(expectedDscMinted, totalDscMinted);
        assertEq(STARTING_BALANCE, expectedCollateralValue);

        console.log("ExpectedDscMinted: ", expectedDscMinted);
        console.log("totalDscMinted :", totalDscMinted);
    }

    function test_redeemCollateralUnderflow() public {
        vm.startPrank(USER);
        ERC20Mock(weth).mint(USER, 2);
        ERC20Mock(weth).approve(address(engine), 2);
        engine.depositCollateral(weth, 2);
        engine.redeemCollateral(weth, 1);
        vm.stopPrank();
    }

    function test_redeemCollateralAsEngineAddress() public {
        address caller = address(engine);
        vm.startPrank(caller);
        ERC20Mock(weth).mint(caller, 2);
        ERC20Mock(weth).approve(address(engine), 2);
        engine.depositCollateral(weth, 2);
        engine.redeemCollateral(weth, 1);
        vm.stopPrank();
    }
}
