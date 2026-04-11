// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";

contract DeployBountyRaffle is Script {
    function run() external returns (BountyRaffle deployed) {
        uint256 privateKey = vm.envUint("PRIVATE_KEY");
        address instructor = vm.envAddress("INSTRUCTOR");
        address treasury = vm.envAddress("TREASURY");
        uint16 feeBps = uint16(vm.envUint("FEE_BPS"));

    if(privateKey == 0){
        revert("PRIVATE_KEY is not set in .env");
    }
    if(treasury == address(0)){
        revert("TREASURY cannot be zero address");
    }
    if(instructor == address(0)){
        revert("INSTRUCTOR cannot be zero address");
    }

        vm.startBroadcast(privateKey);
        deployed = new BountyRaffle(instructor, treasury, feeBps);
        vm.stopBroadcast();

        console.log("BountyRaffle deployed at:", address(deployed));
    }
}