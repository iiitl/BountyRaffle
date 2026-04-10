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

    function testonlyInstructorCanSetTreasury() external {
        address newTreasury = makeAddr("newTreasury");

        vm.prank(alice);
        vm.expectRevert(BountyRaffle.OnlyInstructor.selector);
        raffle.setTreasury(newTreasury);

        vm.prank(instructor);
        raffle.setTreasury(newTreasury);

        assertEq(raffle.treasury(), newTreasury);

    }

    function testRevertIfTreasuryIsZeroAddress() external {
        vm.prank(instructor);

        vm.expectRevert(BountyRaffle.InvalidAddress.selector);
        raffle.setTreasury(address(0));

        vm.prank(instructor);
        raffle.setTreasury(address(1));

        assertEq(raffle.treasury(), address(1));
    }

    function testEmitTreasuryUpdatedEvent() external {

        address oldTreasury = treasury;
        address newTreasury = makeAddr("newTreasury");

        vm.expectEmit(true, true, false, false);
        emit BountyRaffle.TreasuryUpdated(oldTreasury, newTreasury);

        vm.prank(instructor);
        raffle.setTreasury(newTreasury);

        assertEq(raffle.treasury(), newTreasury);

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

    // TODO (Issue #5/#6/#7/#10): expand lifecycle, automation, pagination, and invariant tests.
}
