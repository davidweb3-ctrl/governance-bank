// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/GovernanceToken.sol";
import "../src/Bank.sol";
import "../src/Governor.sol";

/**
 * @title Deploy
 * @dev Deployment script for the Governance Bank system
 * 
 * Usage:
 * forge script script/Deploy.s.sol --rpc-url <RPC_URL> --broadcast --verify
 * 
 * For local testing with Anvil:
 * forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
 */
contract Deploy is Script {
    // Configuration
    uint256 public constant INITIAL_TOKEN_SUPPLY = 10_000_000e18; // 10M tokens
    uint256 public constant INITIAL_BANK_DEPOSIT = 10 ether;

    function run() external {
        // Get deployment private key from environment or use default Anvil key
        uint256 deployerPrivateKey = vm.envOr("PRIVATE_KEY", uint256(0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80));
        
        vm.startBroadcast(deployerPrivateKey);

        console.log("=== Deploying Governance Bank System ===");
        console.log("Deployer:", vm.addr(deployerPrivateKey));
        console.log("");

        // 1. Deploy GovernanceToken
        console.log("1. Deploying GovernanceToken...");
        GovernanceToken token = new GovernanceToken(INITIAL_TOKEN_SUPPLY);
        console.log("   GovernanceToken deployed at:", address(token));
        console.log("   Total supply:", token.totalSupply() / 1e18, "tokens");
        console.log("");

        // 2. Deploy Bank
        console.log("2. Deploying Bank...");
        Bank bank = new Bank();
        console.log("   Bank deployed at:", address(bank));
        console.log("   Initial admin:", bank.admin());
        console.log("");

        // 3. Deposit initial funds to Bank (if deployer has enough ETH)
        if (address(vm.addr(deployerPrivateKey)).balance >= INITIAL_BANK_DEPOSIT) {
            console.log("3. Depositing initial funds to Bank...");
            bank.deposit{value: INITIAL_BANK_DEPOSIT}();
            console.log("   Deposited:", INITIAL_BANK_DEPOSIT / 1e18, "ETH");
            console.log("   Bank balance:", bank.getBalance() / 1e18, "ETH");
            console.log("");
        } else {
            console.log("3. Skipping initial deposit (insufficient balance)");
            console.log("");
        }

        // 4. Deploy Governor
        console.log("4. Deploying Governor...");
        Governor governor = new Governor(address(token));
        console.log("   Governor deployed at:", address(governor));
        console.log("   Governance token:", address(governor.governanceToken()));
        console.log("   Voting delay:", governor.votingDelay(), "blocks");
        console.log("   Voting period:", governor.votingPeriod(), "blocks");
        console.log("   Proposal threshold:", governor.proposalThreshold() / 1e18, "tokens");
        console.log("   Quorum votes:", governor.quorumVotes() / 1e18, "tokens");
        console.log("");

        // 5. Transfer Bank admin to Governor
        console.log("5. Transferring Bank admin to Governor...");
        bank.changeAdmin(address(governor));
        console.log("   New Bank admin:", bank.admin());
        console.log("");

        // 6. Delegate voting power to deployer (for testing)
        console.log("6. Delegating voting power to deployer...");
        token.delegate(vm.addr(deployerPrivateKey));
        console.log("   Deployer voting power:", token.getVotes(vm.addr(deployerPrivateKey)) / 1e18, "tokens");
        console.log("");

        vm.stopBroadcast();

        console.log("=== Deployment Summary ===");
        console.log("GovernanceToken:", address(token));
        console.log("Bank:", address(bank));
        console.log("Governor:", address(governor));
        console.log("");
        console.log("Next steps:");
        console.log("1. Distribute tokens to community members");
        console.log("2. Have token holders delegate voting power");
        console.log("3. Create proposals to manage Bank funds");
        console.log("4. Vote on proposals");
        console.log("5. Execute successful proposals");
    }
}

