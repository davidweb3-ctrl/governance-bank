// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/console.sol";

/**
 * @title GovernanceToken
 * @dev ERC20 token with voting capabilities (delegation and checkpoints)
 */
contract GovernanceToken {
    string public name = "Governance Token";
    string public symbol = "GOV";
    uint8 public constant decimals = 18;
    uint256 public totalSupply;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    // Voting power delegation
    mapping(address => address) public delegates;
    
    // Checkpoint for vote tracking
    struct Checkpoint {
        uint256 fromBlock;
        uint256 votes;
    }
    
    mapping(address => Checkpoint[]) public checkpoints;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event DelegateChanged(address indexed delegator, address indexed fromDelegate, address indexed toDelegate);
    event DelegateVotesChanged(address indexed delegate, uint256 previousBalance, uint256 newBalance);

    constructor(uint256 _initialSupply) {
        _mint(msg.sender, _initialSupply);
    }

    function approve(address spender, uint256 amount) public returns (bool) {
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transfer(address to, uint256 amount) public returns (bool) {
        return _transfer(msg.sender, to, amount);
    }

    function transferFrom(address from, address to, uint256 amount) public returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        require(allowed >= amount, "ERC20: insufficient allowance");
        
        if (allowed != type(uint256).max) {
            allowance[from][msg.sender] = allowed - amount;
        }
        
        return _transfer(from, to, amount);
    }

    function _transfer(address from, address to, uint256 amount) internal returns (bool) {
        require(from != address(0), "ERC20: transfer from zero address");
        require(to != address(0), "ERC20: transfer to zero address");
        require(balanceOf[from] >= amount, "ERC20: insufficient balance");

        balanceOf[from] -= amount;
        balanceOf[to] += amount;

        emit Transfer(from, to, amount);

        // Update voting power
        _moveVotingPower(delegates[from], delegates[to], amount);

        return true;
    }

    function _mint(address to, uint256 amount) internal {
        require(to != address(0), "ERC20: mint to zero address");

        totalSupply += amount;
        balanceOf[to] += amount;

        emit Transfer(address(0), to, amount);
        
        // Update voting power
        _moveVotingPower(address(0), delegates[to], amount);
    }

    /**
     * @dev Delegate votes to another address
     */
    function delegate(address delegatee) public {
        address currentDelegate = delegates[msg.sender];
        uint256 delegatorBalance = balanceOf[msg.sender];
        
        delegates[msg.sender] = delegatee;
        
        emit DelegateChanged(msg.sender, currentDelegate, delegatee);
        
        _moveVotingPower(currentDelegate, delegatee, delegatorBalance);
    }

    /**
     * @dev Get current voting power of an address
     */
    function getVotes(address account) public view returns (uint256) {
        uint256 pos = checkpoints[account].length;
        return pos == 0 ? 0 : checkpoints[account][pos - 1].votes;
    }

    /**
     * @dev Get past voting power at a specific block
     */
    function getPastVotes(address account, uint256 blockNumber) public view returns (uint256) {
        require(blockNumber < block.number, "GovernanceToken: block not yet mined");

        uint256 pos = checkpoints[account].length;
        if (pos == 0) {
            return 0;
        }

        // Check most recent checkpoint
        if (checkpoints[account][pos - 1].fromBlock <= blockNumber) {
            return checkpoints[account][pos - 1].votes;
        }

        // Check if no votes at that block
        if (checkpoints[account][0].fromBlock > blockNumber) {
            return 0;
        }

        // Binary search
        uint256 lower = 0;
        uint256 upper = pos - 1;
        while (upper > lower) {
            uint256 center = upper - (upper - lower) / 2;
            Checkpoint memory cp = checkpoints[account][center];
            if (cp.fromBlock == blockNumber) {
                return cp.votes;
            } else if (cp.fromBlock < blockNumber) {
                lower = center;
            } else {
                upper = center - 1;
            }
        }
        return checkpoints[account][lower].votes;
    }

    /**
     * @dev Move voting power when tokens are transferred or delegated
     */
    function _moveVotingPower(address from, address to, uint256 amount) internal {
        if (from != to && amount > 0) {
            if (from != address(0)) {
                uint256 oldWeight = getVotes(from);
                uint256 newWeight = oldWeight - amount;
                _writeCheckpoint(from, oldWeight, newWeight);
            }

            if (to != address(0)) {
                uint256 oldWeight = getVotes(to);
                uint256 newWeight = oldWeight + amount;
                _writeCheckpoint(to, oldWeight, newWeight);
            }
        }
    }

    /**
     * @dev Write a new checkpoint for voting power
     */
    function _writeCheckpoint(address delegatee, uint256 oldWeight, uint256 newWeight) internal {
        uint256 pos = checkpoints[delegatee].length;

        if (pos > 0 && checkpoints[delegatee][pos - 1].fromBlock == block.number) {
            // Update existing checkpoint for this block
            checkpoints[delegatee][pos - 1].votes = newWeight;
        } else {
            // Create new checkpoint
            checkpoints[delegatee].push(Checkpoint({
                fromBlock: block.number,
                votes: newWeight
            }));
        }

        emit DelegateVotesChanged(delegatee, oldWeight, newWeight);
    }

    /**
     * @dev Get total number of checkpoints for an account
     */
    function numCheckpoints(address account) public view returns (uint256) {
        return checkpoints[account].length;
    }
}

