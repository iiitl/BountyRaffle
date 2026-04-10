// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";



contract DeployBountyRaffle is Script {

        error InvalidInstructorAddress();
        error InvalidTreasuryAddress();
        error InvalidPrivateKey();

    function run() external returns (BountyRaffle deployed) {

        address treasury = vm.envAddress("TREASURY");
        if(treasury==address(0))revert InvalidTreasuryAddress();

        address instructor = vm.envAddress("INSTRUCTOR");
        if(instructor==address(0))revert InvalidInstructorAddress();

        uint256 privateKey = vm.envUint("PRIVATE_KEY");
        if(privateKey==0) revert InvalidPrivateKey();
        

        uint16 feeBps = uint16(vm.envUint("FEE_BPS"));

        vm.startBroadcast(privateKey);
        deployed = new BountyRaffle(instructor, treasury, feeBps);
        vm.stopBroadcast();
    }
}