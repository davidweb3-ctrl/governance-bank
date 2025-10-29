// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/GovernanceToken.sol";
import "../src/Bank.sol";
import "../src/Governor.sol";

contract GovernanceSystemTest is Test {
    GovernanceToken public token;
    Bank public bank;
    Governor public governor;

    address public owner = address(1);
    address public voter1 = address(2);
    address public voter2 = address(3);
    address public voter3 = address(4);
    address public recipient = address(5);

    uint256 public constant INITIAL_SUPPLY = 10000e18;
    uint256 public constant BANK_INITIAL_BALANCE = 100 ether;

    function setUp() public {
        // Deploy contracts
        vm.startPrank(owner);
        
        // Deploy governance token and distribute to voters
        token = new GovernanceToken(INITIAL_SUPPLY);
        
        // Deploy bank and deposit funds
        bank = new Bank();
        vm.deal(owner, BANK_INITIAL_BALANCE);
        bank.deposit{value: BANK_INITIAL_BALANCE}();
        
        // Deploy governor
        governor = new Governor(address(token));
        
        // Transfer bank admin to governor
        bank.changeAdmin(address(governor));
        
        // Distribute tokens to voters
        token.transfer(voter1, 5000e18); // 50%
        token.transfer(voter2, 3000e18); // 30%
        token.transfer(voter3, 2000e18); // 20%
        
        vm.stopPrank();

        // Voters delegate to themselves to activate voting power
        vm.prank(voter1);
        token.delegate(voter1);
        
        vm.prank(voter2);
        token.delegate(voter2);
        
        vm.prank(voter3);
        token.delegate(voter3);

        // Move forward one block so voting power is recorded
        vm.roll(block.number + 1);
    }

    function testTokenSetup() public view {
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
        assertEq(token.balanceOf(voter1), 5000e18);
        assertEq(token.balanceOf(voter2), 3000e18);
        assertEq(token.balanceOf(voter3), 2000e18);
    }

    function testBankSetup() public view {
        assertEq(bank.getBalance(), BANK_INITIAL_BALANCE);
        assertEq(bank.admin(), address(governor));
    }

    function testVotingPower() public view {
        assertEq(token.getVotes(voter1), 5000e18);
        assertEq(token.getVotes(voter2), 3000e18);
        assertEq(token.getVotes(voter3), 2000e18);
    }

    function testCreateProposal() public {
        // Prepare withdrawal call
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Withdraw 10 ETH from bank"
        );

        assertEq(proposalId, 1);
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Pending));
    }

    function testCannotProposeWithoutEnoughTokens() public {
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        address smallHolder = address(6);
        vm.prank(voter1);
        token.transfer(smallHolder, 100e18); // Below threshold
        
        vm.prank(smallHolder);
        token.delegate(smallHolder);
        
        vm.roll(block.number + 1);

        vm.prank(smallHolder);
        vm.expectRevert("Governor: proposer votes below threshold");
        governor.propose(
            address(bank),
            0,
            callData,
            "Should fail"
        );
    }

    function testVotingLifecycle() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Withdraw 10 ETH from bank"
        );

        // Proposal should be Pending
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Pending));

        // Move past voting delay
        vm.roll(block.number + 2);

        // Proposal should be Active
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Active));

        // Vote - voter1 votes For (5000 votes)
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Vote - voter2 votes For (3000 votes)
        vm.prank(voter2);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Vote - voter3 votes Against (2000 votes)
        vm.prank(voter3);
        governor.castVote(proposalId, Governor.VoteType.Against);

        // Check votes
        (
            ,,,,,,,,
            uint256 forVotes,
            uint256 againstVotes,
            uint256 abstainVotes,
            ,
        ) = governor.getProposal(proposalId);

        assertEq(forVotes, 8000e18);
        assertEq(againstVotes, 2000e18);
        assertEq(abstainVotes, 0);

        // Still Active
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Active));

        // Move past voting period
        vm.roll(block.number + 50400);

        // Proposal should be Succeeded (for > against and for >= quorum)
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Succeeded));
    }

    function testSuccessfulProposalExecution() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Withdraw 10 ETH from bank"
        );

        // Move to active state
        vm.roll(block.number + 2);

        // Vote For with majority
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.For);

        vm.prank(voter2);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Execute proposal
        uint256 recipientBalanceBefore = recipient.balance;
        uint256 bankBalanceBefore = bank.getBalance();

        governor.execute(proposalId);

        // Check state
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Executed));

        // Check balances
        assertEq(recipient.balance, recipientBalanceBefore + 10 ether);
        assertEq(bank.getBalance(), bankBalanceBefore - 10 ether);
    }

    function testCannotVoteTwice() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // First vote
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Try to vote again
        vm.prank(voter1);
        vm.expectRevert("Governor: vote already cast");
        governor.castVote(proposalId, Governor.VoteType.For);
    }

    function testCannotVoteBeforeVotingStarts() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        // Try to vote immediately (proposal is Pending)
        vm.prank(voter1);
        vm.expectRevert("Governor: voting is closed");
        governor.castVote(proposalId, Governor.VoteType.For);
    }

    function testCannotVoteAfterVotingEnds() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Try to vote after period ends
        vm.prank(voter1);
        vm.expectRevert("Governor: voting is closed");
        governor.castVote(proposalId, Governor.VoteType.For);
    }

    function testProposalDefeatedByQuorum() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // Only voter3 votes For (2000 tokens, below quorum of 4000)
        vm.prank(voter3);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Proposal should be Defeated (below quorum)
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Defeated));
    }

    function testProposalDefeatedByVotes() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // voter1 votes Against (5000 tokens)
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.Against);

        // voter2 votes For (3000 tokens)
        vm.prank(voter2);
        governor.castVote(proposalId, Governor.VoteType.For);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Proposal should be Defeated (against > for)
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Defeated));
    }

    function testCannotExecuteDefeatedProposal() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // voter1 votes Against
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.Against);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Try to execute
        vm.expectRevert("Governor: proposal not succeeded");
        governor.execute(proposalId);
    }

    function testProposalCancellation() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        // Proposer cancels
        vm.prank(voter1);
        governor.cancel(proposalId);

        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Cancelled));
    }

    function testOnlyProposerCanCancel() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        // voter2 tries to cancel
        vm.prank(voter2);
        vm.expectRevert("Governor: only proposer can cancel");
        governor.cancel(proposalId);
    }

    function testTokenDelegation() public {
        address delegatee = address(7);
        
        // voter3 delegates to delegatee
        vm.prank(voter3);
        token.delegate(delegatee);

        vm.roll(block.number + 1);

        // Check voting power transferred
        assertEq(token.getVotes(voter3), 0);
        assertEq(token.getVotes(delegatee), 2000e18);
    }

    function testMultipleProposals() public {
        // Create first proposal
        bytes memory callData1 = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId1 = governor.propose(
            address(bank),
            0,
            callData1,
            "Proposal 1"
        );

        // Create second proposal
        bytes memory callData2 = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            20 ether
        );

        vm.prank(voter2);
        uint256 proposalId2 = governor.propose(
            address(bank),
            0,
            callData2,
            "Proposal 2"
        );

        assertEq(proposalId1, 1);
        assertEq(proposalId2, 2);
        assertEq(governor.proposalCount(), 2);
    }

    function testAbstainVote() public {
        // Create proposal
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            10 ether
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Test proposal"
        );

        vm.roll(block.number + 2);

        // voter1 votes For
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.For);

        // voter2 abstains
        vm.prank(voter2);
        governor.castVote(proposalId, Governor.VoteType.Abstain);

        // Check votes
        (
            ,,,,,,,,
            uint256 forVotes,
            uint256 againstVotes,
            uint256 abstainVotes,
            ,
        ) = governor.getProposal(proposalId);

        assertEq(forVotes, 5000e18);
        assertEq(againstVotes, 0);
        assertEq(abstainVotes, 3000e18);

        // Move past voting period
        vm.roll(block.number + 50400);

        // Should succeed (for >= quorum and for > against)
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Succeeded));
    }

    function testCompleteGovernanceFlow() public {
        console.log("=== Complete Governance Flow Test ===");
        
        // Step 1: Create proposal
        console.log("\n1. Creating proposal...");
        uint256 withdrawAmount = 25 ether;
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(recipient),
            withdrawAmount
        );

        vm.prank(voter1);
        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Withdraw 25 ETH for community development"
        );
        console.log("   Proposal ID:", proposalId);
        console.log("   State:", uint(governor.state(proposalId)), "(0=Pending)");

        // Step 2: Wait for voting to start
        console.log("\n2. Waiting for voting period to start...");
        vm.roll(block.number + 2);
        console.log("   State:", uint(governor.state(proposalId)), "(1=Active)");

        // Step 3: Cast votes
        console.log("\n3. Casting votes...");
        
        vm.prank(voter1);
        governor.castVote(proposalId, Governor.VoteType.For);
        console.log("   Voter1 voted For with", token.getVotes(voter1) / 1e18, "votes");

        vm.prank(voter2);
        governor.castVote(proposalId, Governor.VoteType.For);
        console.log("   Voter2 voted For with", token.getVotes(voter2) / 1e18, "votes");

        vm.prank(voter3);
        governor.castVote(proposalId, Governor.VoteType.Against);
        console.log("   Voter3 voted Against with", token.getVotes(voter3) / 1e18, "votes");

        // Check vote counts
        (
            ,,,,,,,,
            uint256 forVotes,
            uint256 againstVotes,
            ,,
        ) = governor.getProposal(proposalId);
        console.log("   Total For:", forVotes / 1e18);
        console.log("   Total Against:", againstVotes / 1e18);

        // Step 4: Wait for voting to end
        console.log("\n4. Waiting for voting period to end...");
        vm.roll(block.number + 50400);
        console.log("   State:", uint(governor.state(proposalId)), "(3=Succeeded)");

        // Step 5: Execute proposal
        console.log("\n5. Executing proposal...");
        uint256 bankBalanceBefore = bank.getBalance();
        uint256 recipientBalanceBefore = recipient.balance;
        console.log("   Bank balance before:", bankBalanceBefore / 1e18, "ETH");
        console.log("   Recipient balance before:", recipientBalanceBefore / 1e18, "ETH");

        governor.execute(proposalId);

        console.log("   Bank balance after:", bank.getBalance() / 1e18, "ETH");
        console.log("   Recipient balance after:", recipient.balance / 1e18, "ETH");
        console.log("   State:", uint(governor.state(proposalId)), "(4=Executed)");

        // Verify results
        assertEq(bank.getBalance(), bankBalanceBefore - withdrawAmount);
        assertEq(recipient.balance, recipientBalanceBefore + withdrawAmount);
        assertEq(uint(governor.state(proposalId)), uint(Governor.ProposalState.Executed));

        console.log("\n=== Test Completed Successfully ===");
    }
}

