// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import {AggregatorV3Interface} from "lib/chainlink-local/src/data-feeds/interfaces/AggregatorV3Interface.sol";

/**
 * @title OracleLib
 * @notice A library for interacting with Chainlink price feeds.
 * @dev This library provides functions to fetch the latest price from a Chainlink aggregator and convert it to a uint256 format.
 * If a price is stale or unavailable, it reverts and DSCEngine will be paused. This ensures that the system does not operate on outdated or incorrect price data.
 * @dev The library is designed to be used in conjunction with the DSCEngine contract,
 *  So if chainlink is down, the whole system will be paused and if you have a lot of money in the system......
 *  too bad for you. This is a risk that you take when you use a decentralized system.
 */
library OracleLib {
    error OracleLib__StalePrice();

    uint256 private constant TIMEOUT = 3 hours;

    function staleCheckLaterstRoundData(AggregatorV3Interface priceFeed)
        internal
        view
        returns (uint80, int256, uint256, uint256, uint80)
    {
        (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound) =
            priceFeed.latestRoundData();

        uint256 timeSince = block.timestamp - updatedAt;
        if (timeSince > TIMEOUT) {
            revert OracleLib__StalePrice();
        }
        return (roundId, answer, startedAt, updatedAt, answeredInRound);
    }
}
