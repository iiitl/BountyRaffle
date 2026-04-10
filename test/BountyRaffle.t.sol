// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";

contract BountyRaffleTest is Test {
    BountyRaffle internal raffle;

    address internal instructor = makeAddr("instructor");
    address internal treasury = makeAddr("treasury");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    function setUp() external {
        raffle = new BountyRaffle(instructor, treasury, 500);
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    function testCreateRoundByInstructor() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Week 1", 0.1 ether, uint64(block.timestamp + 1 days), 100);

        (string memory name, uint64 closeTimestamp, uint96 entryFee, uint32 maxParticipants,,) =
            raffle.rounds(roundId);

        assertEq(name, "Week 1");
        assertEq(closeTimestamp, block.timestamp + 1 days);
        assertEq(entryFee, 0.1 ether);
        assertEq(maxParticipants, 100);
    }

    function testEnterAndCloseRound() external {
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Week 1", 0.1 ether, uint64(block.timestamp + 5), 10);

        vm.prank(alice);
        raffle.enterRound{value: 0.1 ether}(roundId);

        vm.prank(bob);
        raffle.enterRound{value: 0.1 ether}(roundId);

        vm.warp(block.timestamp + 6);
        raffle.closeRoundWithPseudoRandom(roundId);

        (, , , , BountyRaffle.RoundStatus status, address winner) = raffle.rounds(roundId);
        assertEq(uint256(status), uint256(BountyRaffle.RoundStatus.Finalized));
        assertTrue(winner == alice || winner == bob);
    }
    function fillRound(uint256 roundId, uint256 count) internal {
    for (uint160 i = 1; i <= count; i++) {
        address user = address(i + 100);
        vm.deal(user, 1 ether);
        vm.prank(user);
        raffle.enterRound{value: 0.1 ether}(roundId);
    }
}

function testGetParticipantsSuccess() public {
    vm.prank(instructor);
    uint256 roundId = raffle.createRound("Test", 0.1 ether, uint64(block.timestamp + 1 days), 10);
    fillRound(roundId, 5);

    address[] memory results = raffle.getParticipants(roundId, 1, 2);

    assertEq(results.length, 2);
    assertEq(results[0], address(102));
    assertEq(results[1], address(103));
}

function testGetParticipants_Clamping() public {
    vm.prank(instructor);
    uint256 roundId = raffle.createRound("Test", 0.1 ether, uint64(block.timestamp + 1 days), 10);
    fillRound(roundId, 3);

    address[] memory results = raffle.getParticipants(roundId, 1, 10);

    assertEq(results.length, 2);
}

function testGetParticipantsRevertInvalidStart() public {
    vm.prank(instructor);
    uint256 roundId = raffle.createRound("Test", 0.1 ether, uint64(block.timestamp + 1 days), 10);
    fillRound(roundId, 2);

    vm.expectRevert("No of participants in this round is smaller Starting point");
    raffle.getParticipants(roundId, 5, 1);
}

function testGetParticipantsEmptyReturn() public {
    vm.prank(instructor);
    uint256 roundId = raffle.createRound("Test", 0.1 ether, uint64(block.timestamp + 1 days), 10);
    
    address[] memory results = raffle.getParticipants(roundId, 0, 0);
    assertEq(results.length, 0);
}

    // TODO (Issue #5/#6/#7/#10): expand lifecycle, automation, pagination, and invariant tests.
}
