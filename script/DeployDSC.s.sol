// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import {Script} from "forge-std/Script.sol";
import {DSCEngine} from "src/DSCEngine.sol";
import {DecentralizedStableCoin} from "src/DecentralizedStableCoin.sol";

contract DeployDSC is Script {
    DSCEngine public engine;
    DecentralizedStableCoin public dsc;

    function run() external returns (DecentralizedStableCoin, DSCEngine) {
        vm.startBroadcast();
        dsc = new DecentralizedStableCoin();
        // engine = new DSCEngine();
        vm.stopBroadcast();
    }
}
