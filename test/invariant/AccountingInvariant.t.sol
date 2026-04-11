// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {BountyRaffle} from "../../src/BountyRaffle.sol";
import {Handler} from "./Handler.t.sol";

contract AccountingInvariant is Test {
    BountyRaffle public raffle;
    Handler public handler;

    address instructor = makeAddr("instructor");
    address treasury = makeAddr("treasury");

    function setUp() public {
        raffle = new BountyRaffle(instructor, treasury, 500); // 5% fee
        handler = new Handler(raffle);

        // Target the handler for invariant testing
        targetContract(address(handler));
    }

    /// @notice Invariant: The contract balance must always be exactly the difference 
    /// between all ETH paid in and all ETH distributed to winners.
    function invariant_solvencyBalance() public view {
        uint256 balance = address(raffle).balance;
        uint256 expectedBalance = handler.ghost_totalPaidIn() - handler.ghost_totalDistributed();
        
        assertEq(balance, expectedBalance, "Solvency mismatch: balance != paidIn - distributed");
    }

    /// @notice Invariant: The accrued instructor fees must never exceed the remaining balance.
    function invariant_feesLeqBalance() public view {
        uint256 accruedFees = raffle.accruedInstructorFees();
        uint256 balance = address(raffle).balance;
        
        assertLe(accruedFees, balance, "Accrued fees exceed contract balance");
    }

    /// @notice Invariant: Total Distributed + Accrued Fees <= Total Paid In
    function invariant_accountingSafety() public view {
        uint256 totalPaidIn = handler.ghost_totalPaidIn();
        uint256 totalDistributed = handler.ghost_totalDistributed();
        uint256 accruedFees = raffle.accruedInstructorFees();

        assertLe(totalDistributed + accruedFees, totalPaidIn, "Total out > Total in");
    }
}
