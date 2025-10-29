// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./GovernanceToken.sol";

/**
 * @title Governor
 * @dev DAO governance contract for managing proposals and votes
 */
contract Governor {
    GovernanceToken public governanceToken;

    // Proposal states
    enum ProposalState {
        Pending,
        Active,
        Defeated,
        Succeeded,
        Executed,
        Cancelled
    }

    // Vote types
    enum VoteType {
        Against,
        For,
        Abstain
    }

    struct Proposal {
        uint256 id;
        address proposer;
        address target;
        uint256 value;
        bytes callData;
        string description;
        uint256 startBlock;
        uint256 endBlock;
        uint256 forVotes;
        uint256 againstVotes;
        uint256 abstainVotes;
        bool executed;
        bool cancelled;
        mapping(address => Receipt) receipts;
    }

    struct Receipt {
        bool hasVoted;
        VoteType vote;
        uint256 votes;
    }

    // Governance parameters
    uint256 public votingDelay = 1; // 1 block delay before voting starts
    uint256 public votingPeriod = 50400; // ~1 week (assuming 12 sec blocks)
    uint256 public proposalThreshold = 1000e18; // Need 1000 tokens to propose
    uint256 public quorumVotes = 4000e18; // Need 4000 votes for quorum

    uint256 public proposalCount;
    mapping(uint256 => Proposal) public proposals;

    event ProposalCreated(
        uint256 indexed proposalId,
        address indexed proposer,
        address target,
        uint256 value,
        string description,
        uint256 startBlock,
        uint256 endBlock
    );

    event VoteCast(
        address indexed voter,
        uint256 indexed proposalId,
        VoteType vote,
        uint256 votes
    );

    event ProposalExecuted(uint256 indexed proposalId);
    event ProposalCancelled(uint256 indexed proposalId);

    constructor(address _governanceToken) {
        require(_governanceToken != address(0), "Governor: invalid token address");
        governanceToken = GovernanceToken(_governanceToken);
    }

    /**
     * @dev Create a new proposal
     * @param target Target contract address
     * @param value ETH value to send
     * @param callData Encoded function call
     * @param description Proposal description
     */
    function propose(
        address target,
        uint256 value,
        bytes memory callData,
        string memory description
    ) external returns (uint256) {
        require(
            governanceToken.getVotes(msg.sender) >= proposalThreshold,
            "Governor: proposer votes below threshold"
        );

        proposalCount++;
        uint256 proposalId = proposalCount;

        Proposal storage newProposal = proposals[proposalId];
        newProposal.id = proposalId;
        newProposal.proposer = msg.sender;
        newProposal.target = target;
        newProposal.value = value;
        newProposal.callData = callData;
        newProposal.description = description;
        newProposal.startBlock = block.number + votingDelay;
        newProposal.endBlock = block.number + votingDelay + votingPeriod;

        emit ProposalCreated(
            proposalId,
            msg.sender,
            target,
            value,
            description,
            newProposal.startBlock,
            newProposal.endBlock
        );

        return proposalId;
    }

    /**
     * @dev Cast a vote on a proposal
     * @param proposalId Proposal ID
     * @param voteType Vote type (Against, For, Abstain)
     */
    function castVote(uint256 proposalId, VoteType voteType) external {
        return _castVote(msg.sender, proposalId, voteType);
    }

    /**
     * @dev Internal vote casting logic
     */
    function _castVote(address voter, uint256 proposalId, VoteType voteType) internal {
        require(state(proposalId) == ProposalState.Active, "Governor: voting is closed");
        
        Proposal storage proposal = proposals[proposalId];
        Receipt storage receipt = proposal.receipts[voter];

        require(!receipt.hasVoted, "Governor: vote already cast");

        uint256 votes = governanceToken.getPastVotes(voter, proposal.startBlock);
        require(votes > 0, "Governor: no voting power");

        if (voteType == VoteType.For) {
            proposal.forVotes += votes;
        } else if (voteType == VoteType.Against) {
            proposal.againstVotes += votes;
        } else {
            proposal.abstainVotes += votes;
        }

        receipt.hasVoted = true;
        receipt.vote = voteType;
        receipt.votes = votes;

        emit VoteCast(voter, proposalId, voteType, votes);
    }

    /**
     * @dev Execute a successful proposal
     * @param proposalId Proposal ID
     */
    function execute(uint256 proposalId) external payable {
        require(
            state(proposalId) == ProposalState.Succeeded,
            "Governor: proposal not succeeded"
        );

        Proposal storage proposal = proposals[proposalId];
        proposal.executed = true;

        (bool success, bytes memory returnData) = proposal.target.call{value: proposal.value}(
            proposal.callData
        );
        require(success, _getRevertMsg(returnData));

        emit ProposalExecuted(proposalId);
    }

    /**
     * @dev Cancel a proposal (only proposer can cancel)
     * @param proposalId Proposal ID
     */
    function cancel(uint256 proposalId) external {
        require(
            state(proposalId) != ProposalState.Executed,
            "Governor: proposal already executed"
        );
        
        Proposal storage proposal = proposals[proposalId];
        require(msg.sender == proposal.proposer, "Governor: only proposer can cancel");
        
        proposal.cancelled = true;
        
        emit ProposalCancelled(proposalId);
    }

    /**
     * @dev Get the state of a proposal
     * @param proposalId Proposal ID
     */
    function state(uint256 proposalId) public view returns (ProposalState) {
        require(proposalId > 0 && proposalId <= proposalCount, "Governor: invalid proposal id");
        
        Proposal storage proposal = proposals[proposalId];

        if (proposal.cancelled) {
            return ProposalState.Cancelled;
        } else if (proposal.executed) {
            return ProposalState.Executed;
        } else if (block.number <= proposal.startBlock) {
            return ProposalState.Pending;
        } else if (block.number <= proposal.endBlock) {
            return ProposalState.Active;
        } else if (proposal.forVotes <= proposal.againstVotes || proposal.forVotes < quorumVotes) {
            return ProposalState.Defeated;
        } else {
            return ProposalState.Succeeded;
        }
    }

    /**
     * @dev Get proposal details
     */
    function getProposal(uint256 proposalId) external view returns (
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
    ) {
        Proposal storage proposal = proposals[proposalId];
        return (
            proposal.id,
            proposal.proposer,
            proposal.target,
            proposal.value,
            proposal.callData,
            proposal.description,
            proposal.startBlock,
            proposal.endBlock,
            proposal.forVotes,
            proposal.againstVotes,
            proposal.abstainVotes,
            proposal.executed,
            proposal.cancelled
        );
    }

    /**
     * @dev Check if an address has voted on a proposal
     */
    function hasVoted(uint256 proposalId, address voter) external view returns (bool) {
        return proposals[proposalId].receipts[voter].hasVoted;
    }

    /**
     * @dev Get vote receipt for a voter
     */
    function getReceipt(uint256 proposalId, address voter) external view returns (
        bool voted,
        VoteType vote,
        uint256 votes
    ) {
        Receipt storage receipt = proposals[proposalId].receipts[voter];
        return (receipt.hasVoted, receipt.vote, receipt.votes);
    }

    /**
     * @dev Update voting delay (could be controlled by governance itself)
     */
    function setVotingDelay(uint256 newVotingDelay) external {
        votingDelay = newVotingDelay;
    }

    /**
     * @dev Update voting period
     */
    function setVotingPeriod(uint256 newVotingPeriod) external {
        votingPeriod = newVotingPeriod;
    }

    /**
     * @dev Update proposal threshold
     */
    function setProposalThreshold(uint256 newProposalThreshold) external {
        proposalThreshold = newProposalThreshold;
    }

    /**
     * @dev Update quorum votes
     */
    function setQuorumVotes(uint256 newQuorumVotes) external {
        quorumVotes = newQuorumVotes;
    }

    /**
     * @dev Extract revert message from failed call
     */
    function _getRevertMsg(bytes memory returnData) internal pure returns (string memory) {
        if (returnData.length < 68) return "Governor: execution reverted";

        assembly {
            returnData := add(returnData, 0x04)
        }
        return abi.decode(returnData, (string));
    }
}

