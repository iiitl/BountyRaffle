// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";

contract BountyRaffleAutomationTest is Test {
    BountyRaffle internal raffle;

    address internal instructor = makeAddr("instructor");
    address internal treasury = makeAddr("treasury");
    address internal alice = makeAddr("alice");

    function setUp() external {
        raffle = new BountyRaffle(instructor, treasury, 500);
        vm.deal(alice, 10 ether);
    }

    function testCheckUpkeepDetectsClosableRound() external {
        // Create a round
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Automation Round", 0.1 ether, uint64(block.timestamp + 10), 10);

        // Enter the round
        vm.prank(alice);
        raffle.enterRound{value: 0.1 ether}(roundId);

        // checkUpkeep should be false initially
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertFalse(upkeepNeeded);

        // Warp time
        vm.warp(block.timestamp + 11);

        // checkUpkeep should be true
        bytes memory performData;
        (upkeepNeeded, performData) = raffle.checkUpkeep("");
        assertTrue(upkeepNeeded);
        
        uint256 decodedId = abi.decode(performData, (uint256));
        assertEq(decodedId, roundId);
    }

    function testCheckUpkeepWithStartingIndex() external {
        vm.startPrank(instructor);
        raffle.createRound("Round 0", 0.1 ether, uint64(block.timestamp + 10), 10);
        raffle.createRound("Round 1", 0.1 ether, uint64(block.timestamp + 10), 10);
        vm.stopPrank();

        // Round 1 is closable (if we have participants)
        vm.startPrank(alice);
        raffle.enterRound{value: 0.1 ether}(0);
        raffle.enterRound{value: 0.1 ether}(1);
        vm.stopPrank();

        vm.warp(block.timestamp + 11);

        // Start scanning from Index 1
        bool upkeepNeeded;
        bytes memory performData;
        (upkeepNeeded, performData) = raffle.checkUpkeep(abi.encode(uint256(1)));
        assertTrue(upkeepNeeded);
        uint256 decodedId = abi.decode(performData, (uint256));
        assertEq(decodedId, 1);
    }

    function testPerformUpkeepValid() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Automation Round", 0.1 ether, uint64(block.timestamp + 10), 10);
        vm.prank(alice);
        raffle.enterRound{value: 0.1 ether}(roundId);
        vm.warp(block.timestamp + 11);

        (, bytes memory performData) = raffle.checkUpkeep("");
        
        raffle.performUpkeep(performData);

        (, , , , BountyRaffle.RoundStatus status, ) = raffle.rounds(roundId);
        assertEq(uint256(status), uint256(BountyRaffle.RoundStatus.Finalized));
    }

    function testPerformUpkeepInvalidData() external {
        // Revert on empty data
        vm.expectRevert(BountyRaffle.InvalidPerformData.selector);
        raffle.performUpkeep("");

        // Revert on short data (less than 32 bytes)
        vm.expectRevert(BountyRaffle.InvalidPerformData.selector);
        raffle.performUpkeep(hex"1234");
    }

    function testPerformUpkeepIneligibleRound() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Automation Round", 0.1 ether, uint64(block.timestamp + 10), 10);
        
        // No participants - not closable
        vm.warp(block.timestamp + 11);
        
        bytes memory performData = abi.encode(roundId);
        
        vm.expectRevert(BountyRaffle.RoundNotClosable.selector);
        raffle.performUpkeep(performData);
    }

    function testPerformUpkeepNonExistentRound() external {
        bytes memory performData = abi.encode(uint256(999));
        
        vm.expectRevert(BountyRaffle.InvalidRound.selector);
        raffle.performUpkeep(performData);
    }

    function testCheckUpkeepFalseIfNoParticipants() external {
        vm.prank(instructor);
        raffle.createRound("Empty Round", 0.1 ether, uint64(block.timestamp + 10), 10);
        
        vm.warp(block.timestamp + 11);
        
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertFalse(upkeepNeeded, "Upkeep should be false if no participants");
    }

    function testCheckUpkeepFalseIfAlreadyFinalized() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Quick Round", 0.1 ether, uint64(block.timestamp + 10), 10);
        vm.prank(alice);
        raffle.enterRound{value: 0.1 ether}(roundId);
        
        vm.warp(block.timestamp + 11);
        
        // Finalize manually first
        raffle.closeRoundWithPseudoRandom(roundId);
        
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertFalse(upkeepNeeded, "Upkeep should be false if round already finalized");
    }

    function testPerformUpkeepRevertsIfAlreadyFinalized() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Quick Round", 0.1 ether, uint64(block.timestamp + 10), 10);
        vm.prank(alice);
        raffle.enterRound{value: 0.1 ether}(roundId);
        
        vm.warp(block.timestamp + 11);
        bytes memory performData = abi.encode(roundId);
        
        // Finalize manually first
        raffle.closeRoundWithPseudoRandom(roundId);
        
        // Now automation tries to close it again
        vm.expectRevert(BountyRaffle.RoundNotClosable.selector);
        raffle.performUpkeep(performData);
    }
}
