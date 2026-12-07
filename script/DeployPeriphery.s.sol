// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";

import {Deploy, IPositionDescriptor, IPositionManager, IStateView, IV4Quoter} from "../test/shared/Deploy.sol";

/// @notice Deploys the v4 periphery used by x-swap on one chain: PositionDescriptor, PositionManager,
/// V4Quoter and StateView. Same contracts and salts as the upstream DeployPosm / DeployV4Quoter /
/// DeployStateView scripts, in one run.
/// @dev Env vars:
///   POOL_MANAGER           required, the deployed v4 PoolManager
///   WRAPPED_NATIVE         required, the chain's wrapped native token (WJOC on Japan Open Chain)
///   PERMIT2                optional, defaults to the canonical Permit2
///   UNSUBSCRIBE_GAS_LIMIT  optional, defaults to 300000 (the value Uniswap deploys with)
///   NATIVE_CURRENCY_LABEL  optional, defaults to "JOC"; at most 32 bytes
///
/// forge script script/DeployPeriphery.s.sol:DeployPeriphery --rpc-url <RPC_URL> --private-key <KEY> --broadcast
contract DeployPeriphery is Script {
    address internal constant CANONICAL_PERMIT2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
    uint256 internal constant DEFAULT_UNSUBSCRIBE_GAS_LIMIT = 300_000;

    function run()
        public
        returns (
            IPositionDescriptor positionDescriptor,
            IPositionManager positionManager,
            IV4Quoter quoter,
            IStateView stateView
        )
    {
        address poolManager = vm.envAddress("POOL_MANAGER");
        address wrappedNative = vm.envAddress("WRAPPED_NATIVE");
        address permit2 = vm.envOr("PERMIT2", CANONICAL_PERMIT2);
        uint256 unsubscribeGasLimit = vm.envOr("UNSUBSCRIBE_GAS_LIMIT", DEFAULT_UNSUBSCRIBE_GAS_LIMIT);
        string memory nativeCurrencyLabel = vm.envOr("NATIVE_CURRENCY_LABEL", string("JOC"));

        require(poolManager.code.length > 0, "POOL_MANAGER has no code");
        require(wrappedNative.code.length > 0, "WRAPPED_NATIVE has no code");
        require(permit2.code.length > 0, "PERMIT2 has no code");
        bytes memory labelBytes = bytes(nativeCurrencyLabel);
        require(labelBytes.length > 0 && labelBytes.length <= 32, "NATIVE_CURRENCY_LABEL must be 1-32 bytes");

        vm.startBroadcast();
        // Safe: the label length is checked to be 1-32 bytes above.
        // forge-lint: disable-next-line(unsafe-typecast)
        positionDescriptor = Deploy.positionDescriptor(poolManager, wrappedNative, bytes32(labelBytes), hex"00");
        positionManager = Deploy.positionManager(
            poolManager, permit2, unsubscribeGasLimit, address(positionDescriptor), wrappedNative, hex"03"
        );
        quoter = Deploy.v4Quoter(poolManager, hex"00");
        stateView = Deploy.stateView(poolManager, hex"00");
        vm.stopBroadcast();

        require(address(positionDescriptor) != address(0), "PositionDescriptor deploy failed");
        require(address(positionManager) != address(0), "PositionManager deploy failed");
        require(address(quoter) != address(0), "V4Quoter deploy failed");
        require(address(stateView) != address(0), "StateView deploy failed");
        require(address(positionManager.poolManager()) == poolManager, "PositionManager poolManager mismatch");
        require(address(quoter.poolManager()) == poolManager, "V4Quoter poolManager mismatch");
        require(address(stateView.poolManager()) == poolManager, "StateView poolManager mismatch");

        console2.log("PoolManager", poolManager);
        console2.log("PositionDescriptor", address(positionDescriptor));
        console2.log("PositionManager", address(positionManager));
        console2.log("V4Quoter", address(quoter));
        console2.log("StateView", address(stateView));
        console2.log("NativeCurrencyLabel", positionDescriptor.nativeCurrencyLabel());
    }
}
