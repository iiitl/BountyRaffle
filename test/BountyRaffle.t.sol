// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../src/BountyRaffle.sol";
import {DeployBountyRaffle} from "../script/DeployBountyRaffle.s.sol";

contract BountyRaffleTest is Test {
    BountyRaffle internal raffle;
    DeployBountyRaffle internal deployer; 



    address internal instructor = makeAddr("instructor");
    address internal treasury = makeAddr("treasury");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    function setUp() external {
        raffle = new BountyRaffle(instructor, treasury, 500);
        deployer = new DeployBountyRaffle();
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
    function test_treasury() external {
        vm.setEnv("PRIVATE_KEY", vm.toString(uint256(0xabc123)));
        vm.setEnv("TREASURY", vm.toString(address(0)));
        vm.setEnv("INSTRUCTOR",vm.toString(address(1)));
        vm.setEnv("FEE_BPS", "500");
        vm.expectRevert(DeployBountyRaffle.InvalidTreasuryAddress.selector);
        deployer.run();
    }
    function testinstructor() external {
        vm.setEnv("PRIVATE_KEY", vm.toString(uint256(0xabc123)));
        vm.setEnv("INSTRUCTOR",vm.toString(address(0)));
        vm.setEnv("TREASURY", vm.toString(address(1)));
        vm.setEnv("FEE_BPS", "500");
        vm.expectRevert(DeployBountyRaffle.InvalidInstructorAddress.selector);
        
        deployer.run();
    }
    function testkey() external {
        vm.setEnv("PRIVATE_KEY", vm.toString(uint256(0)));
        vm.setEnv("INSTRUCTOR",vm.toString(address(1)));
        vm.setEnv("TREASURY", vm.toString(address(1)));
        vm.setEnv("FEE_BPS", "500");
        vm.expectRevert(DeployBountyRaffle.InvalidPrivateKey.selector);
        deployer.run();
    }

    // TODO (Issue #5/#6/#7/#10): expand lifecycle, automation, pagination, and invariant tests.
}
