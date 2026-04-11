// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../../src/BountyRaffle.sol";

contract Handler is Test {
    BountyRaffle public raffle;

    // Ghost variables for accounting
    uint256 public ghost_totalPaidIn;
    uint256 public ghost_totalDistributed;
    
    // Tracker for created rounds
    uint256[] public activeRoundIds;
    mapping(uint256 => bool) public isRoundFinalized;

    address[] public allParticipants;

    constructor(BountyRaffle _raffle) {
        raffle = _raffle;
    }

    function createRound(
        uint96 entryFee,
        uint32 duration,
        uint32 maxParticipants
    ) public {
        entryFee = uint96(bound(entryFee, 0.0001 ether, 10 ether));
        duration = uint32(bound(duration, 1, 30 days));
        maxParticipants = uint32(bound(maxParticipants, 1, 100));

        uint64 closeTimestamp = uint64(block.timestamp + duration);
        
        vm.prank(raffle.instructor());
        uint256 roundId = raffle.createRound("Fuzz Round", entryFee, closeTimestamp, maxParticipants);
        
        activeRoundIds.push(roundId);
    }

    function enterRound(uint256 roundIdIndex, uint256 participantIndex) public {
        if (activeRoundIds.length == 0) return;
        
        uint256 roundId = activeRoundIds[roundIdIndex % activeRoundIds.length];
        
        (, uint64 closeTimestamp, uint96 entryFee, uint32 maxParticipants, BountyRaffle.RoundStatus status,) = raffle.rounds(roundId);
        uint256 currentParticipants = raffle.getParticipantCount(roundId);

        if (status != BountyRaffle.RoundStatus.Open) return;
        if (currentParticipants >= maxParticipants) return;
        if (block.timestamp >= closeTimestamp) return;
        
        address participant = address(uint160(uint256(keccak256(abi.encodePacked(participantIndex)))));
        if (participant == address(raffle) || participant == address(this) || participant == address(0)) return;
        
        vm.deal(participant, entryFee);
        vm.prank(participant);
        try raffle.enterRound{value: entryFee}(roundId) {
            ghost_totalPaidIn += entryFee;
            allParticipants.push(participant);
        } catch {
            // If it reverts, we don't update our ghost variable
        }
    }

    function closeRound(uint256 roundIdIndex) public {
        if (activeRoundIds.length == 0) return;
        
        uint256 roundId = activeRoundIds[roundIdIndex % activeRoundIds.length];
        if (isRoundFinalized[roundId]) return;

        (,, uint96 entryFee, , BountyRaffle.RoundStatus status,) = raffle.rounds(roundId);
        uint256 participantCount = raffle.getParticipantCount(roundId);

        if (status != BountyRaffle.RoundStatus.Open || participantCount == 0) return;

        // Ensure time has passed
        (, uint64 closeTimestamp, , , ,) = raffle.rounds(roundId);
        if (block.timestamp < closeTimestamp) {
            vm.warp(closeTimestamp + 1);
        }

        // Use the fee bps at the moment of finalization
        uint256 pool = uint256(entryFee) * participantCount;
        uint256 currentFeeBps = raffle.instructorFeeBps();
        uint256 fee = (pool * currentFeeBps) / 10000;
        uint256 expectedPayout = pool - fee;

        try raffle.closeRoundWithPseudoRandom(roundId) {
            isRoundFinalized[roundId] = true;
        } catch {
            // Round finalize failed
        }
    }

    function setInstructorFeeBps(uint16 newFeeBps) public {
        newFeeBps = uint16(bound(newFeeBps, 0, 2000));
        
        vm.prank(raffle.instructor());
        raffle.setInstructorFeeBps(newFeeBps);
    }

    function withdrawPayout(uint256 participantIndex) public {
        if (allParticipants.length == 0) return;
        address participant = allParticipants[participantIndex % allParticipants.length];
        
        uint256 balanceBefore = address(participant).balance;
        uint256 pending = raffle.pendingWithdrawals(participant);
        if (pending == 0) return;

        vm.prank(participant);
        try raffle.withdrawPayout() {
            uint256 balanceAfter = address(participant).balance;
            ghost_totalDistributed += (balanceAfter - balanceBefore);
        } catch {}
    }

    function claimInstructorFees() public {
        uint256 fees = raffle.accruedInstructorFees();
        if (fees == 0) return;

        address treasury = raffle.treasury();
        uint256 balanceBefore = address(treasury).balance;

        // Any address can trigger the claim since it goes to treasury
        raffle.claimInstructorFees();
        
        uint256 balanceAfter = address(treasury).balance;
        ghost_totalDistributed += (balanceAfter - balanceBefore);
    }
}
