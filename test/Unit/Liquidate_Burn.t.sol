// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {DSCEngine} from "src/DSCEngine.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";
import {DeployDSC} from "script/DeployDSC.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {MockV3Aggregator} from "test/Mocks/MockV3Aggregator.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DSCEngineTest is Test {
    // =========================================================
    //                      STATE
    // =========================================================
    DSCEngine public engine;
    DeployDSC public deployer;
    DecentralizedStableCoin public dsc;
    HelperConfig public config;

    address ethUsdPriceFeed;
    address btcUsdPriceFeed;
    address weth;
    address wbtc;

    address public USER = makeAddr("user");
    address public LIQUIDATOR = makeAddr("liquidator");
    address public USER_TWO = makeAddr("userTwo");

    uint256 public constant STARTING_BALANCE = 100 ether;
    uint256 public constant AMOUNT_COLLATERAL = 10 ether;
    uint256 public constant LIQUIDATION_BONUS = 10;
    uint256 public constant LIQUIDATION_PRECISION = 100;
    uint256 public constant MIN_HEALTH_FACTOR = 1e18;

    // =========================================================
    //                       SETUP
    // =========================================================
    function setUp() external {
        deployer = new DeployDSC();
        (dsc, engine, config) = deployer.run();
        (ethUsdPriceFeed, btcUsdPriceFeed, weth, wbtc,) = config.activeNetworkConfig();

        // Fund users
        ERC20Mock(weth).mint(USER, STARTING_BALANCE);
        ERC20Mock(wbtc).mint(USER, STARTING_BALANCE);
        ERC20Mock(weth).mint(LIQUIDATOR, STARTING_BALANCE);
        ERC20Mock(weth).mint(USER_TWO, STARTING_BALANCE);
    }

    // =========================================================
    //         DIAGNOSTIC: verify setup is not broken
    // =========================================================
    /// @notice If this fails with `tokenNotAllowed`, your HelperConfig is
    ///         returning a DIFFERENT `weth` than what `DeployDSC.run()`
    ///         registered in the engine. Fix HelperConfig caching.
    function test_Setup_UsesCorrectWeth() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), 1 ether);
        engine.depositCollateral(weth, 1 ether); // ← will revert if mismatch
        vm.stopPrank();
    }

    // =========================================================
    //                    HELPERS
    // =========================================================
    modifier depositCollateral() {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), AMOUNT_COLLATERAL);
        engine.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        _;
    }

    function _depositAndMint(address who, uint256 collateral, uint256 dscAmount) internal {
        vm.startPrank(who);
        ERC20Mock(weth).approve(address(engine), collateral);
        engine.depositCollateral(weth, collateral);
        engine.mintDsc(dscAmount);
        vm.stopPrank();
    }

    function _setupLiquidator(uint256 collateral, uint256 dscAmount) internal {
        vm.startPrank(LIQUIDATOR);
        ERC20Mock(weth).approve(address(engine), collateral);
        engine.depositCollateral(weth, collateral);
        engine.mintDsc(dscAmount);
        dsc.approve(address(engine), type(uint256).max);
        vm.stopPrank();
    }

    function _dropEthPrice(uint256 newPrice) internal {
        MockV3Aggregator(ethUsdPriceFeed).updateAnswer(int256(newPrice));
    }

    // =========================================================
    //               CONSTRUCTOR / PRICE TESTS
    // =========================================================
    address[] public tokenAddresses;
    address[] public priceFeedAddresses;

    function testRevertIfTokenLengthDoesNotMatchPriceFeed() public {
        tokenAddresses.push(weth);
        priceFeedAddresses.push(ethUsdPriceFeed);
        priceFeedAddresses.push(btcUsdPriceFeed);

        vm.expectRevert(DSCEngine.DSCEngine__TokenAddressLengthAndPriceFeedAddressLengthMustBeSame.selector);
        new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
    }

    function testGetUsdValue() public view {
        uint256 usdAmount = 15e18;
        uint256 expectedAmount = 30000e18; // 15 ETH * $2000
        assertEq(engine.getUsdValue(weth, usdAmount), expectedAmount);
    }

    function testGetTokenAmountFromUsd() public view {
        uint256 usdAmount = 100 ether;
        uint256 expectedWeth = 0.05 ether; // $100 / $2000
        assertEq(engine.getTokenAmountFromUsd(weth, usdAmount), expectedWeth);
    }

    // =========================================================
    //               depositCollateral TESTS
    // =========================================================
    function testRevertIfCollateralZero() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), AMOUNT_COLLATERAL);
        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.depositCollateral(weth, 0);
        vm.stopPrank();
    }

    function testInvalidToken() public {
        vm.prank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__tokenNotAllowed.selector);
        engine.depositCollateral(address(0), 1);
    }

    function testRevertWithUnapprovedToken() public {
        ERC20Mock newToken = new ERC20Mock();
        vm.prank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__tokenNotAllowed.selector);
        engine.depositCollateral(address(newToken), AMOUNT_COLLATERAL);
    }

    function testDepositCollateralSuccessful() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), 1 ether);
        engine.depositCollateral(weth, 1 ether);
        vm.stopPrank();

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
        engine.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    function testCanDepositCollateralAndGetInfo() public depositCollateral {
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = engine.getAccountInfo(USER);

        uint256 expectedDscMinted = 0;
        uint256 expectedTokenAmount = engine.getTokenAmountFromUsd(weth, collateralValueInUsd);

        assertEq(expectedDscMinted, totalDscMinted);
        assertEq(AMOUNT_COLLATERAL, expectedTokenAmount);
    }

    // =========================================================
    //            mintDsc / _revertIfHealthFactorIsBroken
    // =========================================================
    function testMintWithGoodHealthFactor() public depositCollateral {
        vm.prank(USER);
        engine.mintDsc(1 ether);

        (uint256 minted,) = engine.getAccountInfo(USER);
        assertEq(minted, 1 ether);
    }

    function test_MintDsc_RevertsIfBreaksHealthFactor() public depositCollateral {
        // 10 WETH @ $2000 = $20k, threshold 50% → max $10k debt
        // Minting 10,001 DSC → HF = 10000/10001 < 1
        vm.prank(USER);
        vm.expectRevert();
        engine.mintDsc(10_001e18);
    }

    function test_MintDsc_RevertsIfZero() public depositCollateral {
        vm.prank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.mintDsc(0);
    }

    // =========================================================
    //                    burnDsc TESTS
    // =========================================================
    function test_BurnDsc_RevertsIfZero() public {
        _depositAndMint(USER, 10 ether, 1000e18);
        vm.prank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.burnDSC(0);
    }

    // function test_BurnDsc_RevertsIfNotApproved() public {
    //     _depositAndMint(USER, 10 ether, 1000e18);
    //     vm.prank(USER);
    //     vm.expectRevert(DSCEngine.DSCEngine__TransferFailed.selector);
    //     engine.burnDSC(500e18);
    // }

    function test_BurnDsc_RevertsIfInsufficientBalance() public {
        _depositAndMint(USER, 10 ether, 1000e18);

        vm.startPrank(USER);
        dsc.approve(address(engine), type(uint256).max);
        // Try to burn more than minted → underflow in s_DSCMinted
        vm.expectRevert();
        engine.burnDSC(2000e18);
        vm.stopPrank();
    }

    // function test_BurnDsc_RevertsIfBalanceLessThanAmount() public {
    //     _depositAndMint(USER, 10 ether, 1000e18);

    //     // Move DSC out so balance < burn amount
    //     vm.prank(USER);
    //     dsc.transfer(USER_TWO, 600e18);

    //     vm.startPrank(USER);
    //     dsc.approve(address(engine), type(uint256).max);
    //     vm.expectRevert(DSCEngine.DSCEngine__TransferFailed.selector);
    //     engine.burnDSC(500e18); // balance is 400
    //     vm.stopPrank();
    // }
    function test_BurnDsc_RevertsIfNotApproved() public {
        _depositAndMint(USER, 10 ether, 1000e18);
        vm.prank(USER);
        // OZ v5 ERC20 reverts with ERC20InsufficientAllowance
        vm.expectRevert(
            abi.encodeWithSignature(
                "ERC20InsufficientAllowance(address,uint256,uint256)",
                address(engine), // spender
                0, // current allowance
                500e18 // required
            )
        );
        engine.burnDSC(500e18);
    }

    function test_BurnDsc_RevertsIfBalanceLessThanAmount() public {
        _depositAndMint(USER, 10 ether, 1000e18);

        vm.prank(USER);
        dsc.transfer(USER_TWO, 600e18); // balance becomes 400e18

        vm.startPrank(USER);
        dsc.approve(address(engine), type(uint256).max);
        vm.expectRevert(
            abi.encodeWithSignature(
                "ERC20InsufficientBalance(address,uint256,uint256)",
                USER, // owner whose balance is insufficient
                400e18, // current balance
                500e18 // required
            )
        );
        engine.burnDSC(500e18);
        vm.stopPrank();
    }

    function test_BurnDsc_BurnsTokensAndDecreasesMinted() public {
        _depositAndMint(USER, 10 ether, 1000e18);
        uint256 totalSupplyBefore = dsc.totalSupply();

        vm.startPrank(USER);
        dsc.approve(address(engine), 500e18);
        engine.burnDSC(500e18);
        vm.stopPrank();

        assertEq(dsc.balanceOf(USER), 500e18);
        assertEq(dsc.totalSupply(), totalSupplyBefore - 500e18);

        (uint256 mintedAfter,) = engine.getAccountInfo(USER);
        assertEq(mintedAfter, 500e18);
    }

    function test_BurnDsc_BurnExactBalance() public {
        _depositAndMint(USER, 10 ether, 1000e18);

        vm.startPrank(USER);
        dsc.approve(address(engine), 1000e18);
        engine.burnDSC(1000e18);
        vm.stopPrank();

        assertEq(dsc.balanceOf(USER), 0);
        assertEq(dsc.totalSupply(), 0);

        (uint256 mintedAfter,) = engine.getAccountInfo(USER);
        assertEq(mintedAfter, 0);
    }

    // =========================================================
    //                    healthFactor TESTS
    // =========================================================
    function test_HealthFactor_CorrectValue() public {
        // 10 WETH @ $2000 = $20k → threshold $10k. Mint $5k → HF = 2.0
        _depositAndMint(USER, 10 ether, 5_000e18);
        assertEq(engine._healthFactor(USER), 2e18);
    }

    function test_HealthFactor_MaxUintWhenNoDebt() public {
        vm.startPrank(USER);
        ERC20Mock(weth).approve(address(engine), 10 ether);
        engine.depositCollateral(weth, 10 ether);
        vm.stopPrank();

        assertEq(engine._healthFactor(USER), type(uint256).max);
    }

    function test_HealthFactor_UpdatesWithPrice() public {
        _depositAndMint(USER, 10 ether, 5_000e18);
        uint256 hfBefore = engine._healthFactor(USER);

        _dropEthPrice(1000e8);
        uint256 hfAfter = engine._healthFactor(USER);

        assertEq(hfBefore, 2e18);
        assertEq(hfAfter, 1e18); // halved
    }

    // =========================================================
    //       redeemCollateral (covers _redeemCollateral)
    // =========================================================
    // NOTE: `_redeemCollateral` in your source has a bug —
    //   `transferFrom(to, address(this), amount)` should be
    //   `transfer(to, amount)`. These tests assume the FIXED version.

    function test_RedeemCollateral_TransfersToUser() public depositCollateral {
        uint256 wethBalanceBefore = ERC20Mock(weth).balanceOf(USER);

        vm.prank(USER);
        engine.redeemCollateral(weth, 5 ether);

        assertEq(ERC20Mock(weth).balanceOf(USER), wethBalanceBefore + 5 ether);
    }

    function test_RedeemCollateral_EmitsEvent() public depositCollateral {
        vm.prank(USER);
        vm.expectEmit(true, true, true, false, address(engine));
        emit DSCEngine.CollateralRedeemed(USER, USER, weth, 5 ether);
        engine.redeemCollateral(weth, 5 ether);
    }

    function test_RedeemCollateral_RevertsIfZero() public depositCollateral {
        vm.prank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.redeemCollateral(weth, 0);
    }

    function test_RedeemCollateral_RevertsIfBreaksHealthFactor() public {
        // Deposit 10 WETH, mint 10,000 DSC → HF = 1.0 (at threshold)
        _depositAndMint(USER, 10 ether, 10_000e18);

        vm.prank(USER);
        vm.expectRevert();
        engine.redeemCollateral(weth, 1 ether); // would drop HF below 1
    }

    // =========================================================
    //                    liquidate TESTS
    // =========================================================
    // NOTE: These tests assume `_redeemCollateral` bug is FIXED.
    //       With the buggy version, liquidate transfers collateral
    //       FROM the liquidator TO the engine (wrong direction).

    function test_Liquidate_RevertsIfZeroDebt() public {
        _depositAndMint(USER, 10 ether, 9_000e18);
        _dropEthPrice(1500e8);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        vm.prank(LIQUIDATOR);
        vm.expectRevert(DSCEngine.DSCEngine__AmountShouldNotBeZero.selector);
        engine.liquidate(weth, USER, 0);
    }

    function test_Liquidate_RevertsIfHealthy() public {
        _depositAndMint(USER, 10 ether, 1_000e18); // HF way above 1
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        vm.prank(LIQUIDATOR);
        vm.expectRevert(DSCEngine.DSCEngine__HealthFactorOK.selector);
        engine.liquidate(weth, USER, 500e18);
    }

    function test_Liquidate_HappyPath() public {
        // USER: 10 WETH @ $2000 = $20k, mint 9,000 DSC → HF ≈ 1.111
        _depositAndMint(USER, 10 ether, 9_000e18);
        // Price drops → HF ≈ 0.833 → liquidatable
        _dropEthPrice(1500e8);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        uint256 userCollateralBefore = engine.getCollateralBalanceOfUser(USER, weth);
        uint256 startHF = engine._healthFactor(USER);

        // Liquidate 3000 DSC:
        //   collateral = 3000/1500 = 2 WETH
        //   bonus = 0.2 WETH
        //   total = 2.2 WETH
        vm.prank(LIQUIDATOR);
        engine.liquidate(weth, USER, 3000e18);

        // uint256 userCollateralAfter = engine.getAccountCollateralValue(USER);
        // assertEq(userCollateralBefore - userCollateralAfter, 2.2 ether);

        // (uint256 userDebtAfter, ) = engine.getAccountInfo(USER);
        // assertEq(userDebtAfter, 6_000e18);

        // assertGt(engine._healthFactor(USER), startHF);

        // After
        uint256 userCollateralAfter = engine.getCollateralBalanceOfUser(USER, weth);
        assertEq(userCollateralBefore - userCollateralAfter, 2.2 ether); // ✅ token units

        (uint256 userDebtAfter,) = engine.getAccountInfo(USER);
        assertEq(userDebtAfter, 6_000e18);

        assertGt(engine._healthFactor(USER), startHF);
    }

    function test_Liquidate_LiquidatorReceivesBonusCollateral() public {
        _depositAndMint(USER, 10 ether, 9_000e18);
        _dropEthPrice(1500e8);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        uint256 liqWethBefore = ERC20Mock(weth).balanceOf(LIQUIDATOR);

        vm.prank(LIQUIDATOR);
        engine.liquidate(weth, USER, 3000e18);

        // 2 WETH payment + 0.2 WETH bonus = 2.2 WETH
        assertEq(ERC20Mock(weth).balanceOf(LIQUIDATOR) - liqWethBefore, 2.2 ether);
    }

    function test_Liquidate_EmitsCollateralRedeemed() public {
        _depositAndMint(USER, 10 ether, 9_000e18);
        _dropEthPrice(1500e8);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        vm.prank(LIQUIDATOR);
        vm.expectEmit(true, true, true, false, address(engine));
        emit DSCEngine.CollateralRedeemed(USER, LIQUIDATOR, weth, 2.2 ether);
        engine.liquidate(weth, USER, 3000e18);
    }

    function test_Liquidate_RevertsIfHealthFactorNotImproved() public {
        // USER: 1 WETH @ $2000 = $2k, mint 999 DSC → HF ≈ 1.001
        _depositAndMint(USER, 1 ether, 999e18);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        // Price crashes → HF ≈ 0.25. D/C ratio too high; liquidation
        // *lowers* HF (bonus eats more collateral than debt reduction).
        _dropEthPrice(500e8);

        vm.prank(LIQUIDATOR);
        vm.expectRevert(); // DSCEngine__HealthFactorNotImproved
        engine.liquidate(weth, USER, 100e18);
    }

    function test_Liquidate_RevertsIfLiquidatorHealthFactorBreaks() public {
        // USER: 10 WETH, mint 9,999 DSC (HF ≈ 1.0001)
        _depositAndMint(USER, 10 ether, 9_999e18);

        // LIQUIDATOR: 100 WETH, mint 99,999 DSC (HF ≈ 1.00001)
        vm.startPrank(LIQUIDATOR);
        ERC20Mock(weth).approve(address(engine), STARTING_BALANCE);
        engine.depositCollateral(weth, STARTING_BALANCE);
        engine.mintDsc(99_999e18);
        dsc.approve(address(engine), type(uint256).max);
        vm.stopPrank();

        // Price drops → both become unhealthy. Liquidator gains only
        // a tiny bit of collateral from this liquidation → still < 1.
        _dropEthPrice(1500e8);

        vm.prank(LIQUIDATOR);
        vm.expectRevert(); // DSCEngine__BreaksHealthFactor
        engine.liquidate(weth, USER, 1_000e18);
    }

    function test_Liquidate_PartialDebt() public {
        _depositAndMint(USER, 10 ether, 9_000e18);
        _dropEthPrice(1500e8);
        _setupLiquidator(STARTING_BALANCE, 5000e18);

        vm.prank(LIQUIDATOR);
        engine.liquidate(weth, USER, 1_000e18);

        (uint256 debtAfter,) = engine.getAccountInfo(USER);
        assertEq(debtAfter, 8_000e18);
    }

    // =========================================================
    //           Liquidate with WBTC collateral
    // =========================================================
    function test_Liquidate_WithBTCCollateral() public {
        // USER: 10 WBTC @ $1000 = $10k, mint 4000 DSC → HF = 1.25
        vm.startPrank(USER);
        ERC20Mock(wbtc).approve(address(engine), 10 ether);
        engine.depositCollateral(wbtc, 10 ether);
        engine.mintDsc(4_000e18);
        vm.stopPrank();

        // BTC drops to $500 → HF = 0.625 (liquidatable)
        MockV3Aggregator(btcUsdPriceFeed).updateAnswer(500e8);

        _setupLiquidator(STARTING_BALANCE, 5000e18);

        uint256 hfBefore = engine._healthFactor(USER);
        vm.prank(LIQUIDATOR);
        engine.liquidate(wbtc, USER, 1_000e18);

        assertGt(engine._healthFactor(USER), hfBefore);
    }

    function test_GetTokenAmountFromUsd_Price1500() public {
        MockV3Aggregator(ethUsdPriceFeed).updateAnswer(1500e8);
        uint256 result = engine.getTokenAmountFromUsd(weth, 3000e18);
        console.log("Result (should be 2e18):", result);
        assertEq(result, 2e18);
    }
}
