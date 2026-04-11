// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";

contract MaliciousWinner {
    BountyRaffle public raffle;
    uint256 public attackCount;

    constructor(BountyRaffle _raffle) {
        raffle = _raffle;
    }

    receive() external payable {
        if (attackCount < 1) {
            attackCount++;
            raffle.withdrawPayout();
        }
    }

    function enter(uint256 roundId) external payable {
        raffle.enterRound{value: msg.value}(roundId);
    }
}

contract BountyRaffleSecurityTest is Test {
    BountyRaffle public raffle;
    MaliciousWinner public malicious;

    address instructor = makeAddr("instructor");
    address treasury = makeAddr("treasury");

    function setUp() public {
        raffle = new BountyRaffle(instructor, treasury, 500);
        malicious = new MaliciousWinner(raffle);
    }

    function test_Reentrancy_Fail() public {
        // 1. Create a round
        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Security Round", 1 ether, uint64(block.timestamp + 10), 10);

        // 2. Malicious contract enters
        vm.deal(address(malicious), 1 ether);
        malicious.enter{value: 1 ether}(roundId);

        // 3. Close round (malicious is the only winner)
        vm.warp(block.timestamp + 11);
        raffle.closeRoundWithPseudoRandom(roundId);

        // Verify balance is allocated
        uint256 expectedPayout = 0.95 ether;
        assertEq(raffle.pendingWithdrawals(address(malicious)), expectedPayout);

        // 4. Attempt withdrawal (this should trigger reentrancy attempt in receive)
        // Since we have a ReentrancyGuard, it should revert with ReentrancyRequested()
        vm.expectRevert(BountyRaffle.ReentrancyRequested.selector);
        vm.prank(address(malicious));
        raffle.withdrawPayout();
    }

    function test_FailedTransfer_DoesNotBlockOthers() public {
        // Create a contract that reverts on receive
        RevertingContract reverter = new RevertingContract();

        vm.prank(instructor);
        uint256 roundId = raffle.createRound("Failing Round", 1 ether, uint64(block.timestamp + 10), 10);

        // Reverter enters
        vm.deal(address(reverter), 1 ether);
        vm.prank(address(reverter));
        raffle.enterRound{value: 1 ether}(roundId);

        // Close round
        vm.warp(block.timestamp + 11);
        raffle.closeRoundWithPseudoRandom(roundId);

        // Reverter tries to withdraw and fails
        vm.expectRevert("I refuse money");
        vm.prank(address(reverter));
        raffle.withdrawPayout();

        // 5. Ensure the contract is still solvent and others could still function
        // (In this case, just check that treasury can still claim fees)
        uint256 treasuryBalanceBefore = treasury.balance;
        raffle.claimInstructorFees();
        assertEq(treasury.balance, treasuryBalanceBefore + 0.05 ether);
    }
}

contract RevertingContract {
    receive() external payable {
        revert("I refuse money");
    }
}
