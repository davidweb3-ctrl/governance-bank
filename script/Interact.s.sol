// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/GovernanceToken.sol";
import "../src/Bank.sol";
import "../src/Governor.sol";

/**
 * @title Interact
 * @dev Script for interacting with deployed contracts
 * 
 * This script demonstrates a complete governance flow:
 * 1. Create a proposal to withdraw funds from Bank
 * 2. Cast votes on the proposal
 * 3. Execute the proposal
 * 
 * Usage:
 * 1. First, set the deployed contract addresses in the script
 * 2. Run: forge script script/Interact.s.sol --rpc-url <RPC_URL> --broadcast
 */
contract Interact is Script {
    // !!! Replace these with your deployed contract addresses !!!
    address public TOKEN_ADDRESS = address(0); // Replace with deployed GovernanceToken address
    address payable public BANK_ADDRESS = payable(address(0));  // Replace with deployed Bank address
    address public GOVERNOR_ADDRESS = address(0); // Replace with deployed Governor address
    
    // Recipient for the withdrawal
    address public RECIPIENT = address(0x1234567890123456789012345678901234567890);
    uint256 public WITHDRAW_AMOUNT = 1 ether;

    function run() external {
        // Check if addresses are set
        require(TOKEN_ADDRESS != address(0), "Please set TOKEN_ADDRESS");
        require(BANK_ADDRESS != address(0), "Please set BANK_ADDRESS");
        require(GOVERNOR_ADDRESS != address(0), "Please set GOVERNOR_ADDRESS");

        uint256 deployerPrivateKey = vm.envOr("PRIVATE_KEY", uint256(0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80));
        address deployer = vm.addr(deployerPrivateKey);

        // Load contracts
        GovernanceToken token = GovernanceToken(TOKEN_ADDRESS);
        Bank bank = Bank(BANK_ADDRESS);
        Governor governor = Governor(GOVERNOR_ADDRESS);

        console.log("=== Governance Interaction Demo ===");
        console.log("User:", deployer);
        console.log("Token:", address(token));
        console.log("Bank:", address(bank));
        console.log("Governor:", address(governor));
        console.log("");

        vm.startBroadcast(deployerPrivateKey);

        // Check voting power
        uint256 votingPower = token.getVotes(deployer);
        console.log("Your voting power:", votingPower / 1e18, "tokens");
        require(votingPower >= governor.proposalThreshold(), "Insufficient voting power to propose");
        console.log("");

        // Step 1: Create Proposal
        console.log("Step 1: Creating proposal...");
        bytes memory callData = abi.encodeWithSelector(
            bank.withdraw.selector,
            payable(RECIPIENT),
            WITHDRAW_AMOUNT
        );

        uint256 proposalId = governor.propose(
            address(bank),
            0,
            callData,
            "Withdraw funds for community development"
        );
        console.log("   Proposal created with ID:", proposalId);
        console.log("   State:", uint(governor.state(proposalId)), "(0=Pending)");
        console.log("");

        // Step 2: Wait for voting to start (simulate by rolling blocks)
        console.log("Step 2: Waiting for voting to start...");
        console.log("   In production, you would wait for votingDelay blocks");
        console.log("   For demo purposes, use vm.roll() in tests");
        console.log("");

        // Note: In a real scenario, you would wait for the voting delay
        // Then cast your vote using:
        // governor.castVote(proposalId, Governor.VoteType.For);

        console.log("Step 3: After voting delay, cast your vote:");
        console.log("   cast send <GOVERNOR> 'castVote(uint256,uint8)' <PROPOSAL_ID> 1 --private-key $PRIVATE_KEY");
        console.log("   Vote types: 0=Against, 1=For, 2=Abstain");
        console.log("");

        console.log("Step 4: After voting period ends, check proposal state:");
        console.log("   cast call <GOVERNOR> 'state(uint256)' <PROPOSAL_ID>");
        console.log("");

        console.log("Step 5: If proposal succeeded (state=3), execute it:");
        console.log("   cast send <GOVERNOR> 'execute(uint256)' <PROPOSAL_ID> --private-key $PRIVATE_KEY");
        console.log("");

        vm.stopBroadcast();

        console.log("=== Demo Complete ===");
    }

    /**
     * @dev Helper function to check proposal status
     */
    function checkProposal(uint256 proposalId) public view {
        Governor governor = Governor(GOVERNOR_ADDRESS);
        
        (
            uint256 id,
            address proposer,
            address target,
            uint256 value,
            bytes memory callData,
            string memory description,
            uint256 startBlock,
            uint256 endBlock,
            uint256 forVotes,
            uint256 againstVotes,
            uint256 abstainVotes,
            bool executed,
            bool cancelled
        ) = governor.getProposal(proposalId);

        console.log("=== Proposal", id, "===");
        console.log("Proposer:", proposer);
        console.log("Target:", target);
        console.log("Value:", value);
        console.log("Description:", description);
        console.log("Start block:", startBlock);
        console.log("End block:", endBlock);
        console.log("For votes:", forVotes / 1e18);
        console.log("Against votes:", againstVotes / 1e18);
        console.log("Abstain votes:", abstainVotes / 1e18);
        console.log("Executed:", executed);
        console.log("Cancelled:", cancelled);
        console.log("State:", uint(governor.state(proposalId)));
    }
}

