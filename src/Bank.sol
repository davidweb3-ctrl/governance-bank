// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title Bank
 * @dev Manages funds with admin-controlled withdrawals
 */
contract Bank {
    address public admin;

    event Deposit(address indexed from, uint256 amount);
    event Withdrawal(address indexed to, uint256 amount);
    event AdminChanged(address indexed oldAdmin, address indexed newAdmin);

    modifier onlyAdmin() {
        require(msg.sender == admin, "Bank: caller is not the admin");
        _;
    }

    constructor() {
        admin = msg.sender;
    }

    /**
     * @dev Accept ETH deposits
     */
    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    /**
     * @dev Deposit ETH to the bank
     */
    function deposit() external payable {
        require(msg.value > 0, "Bank: deposit amount must be greater than 0");
        emit Deposit(msg.sender, msg.value);
    }

    /**
     * @dev Withdraw funds from the bank (admin only)
     * @param to Address to send funds to
     * @param amount Amount to withdraw
     */
    function withdraw(address payable to, uint256 amount) external onlyAdmin {
        require(to != address(0), "Bank: cannot withdraw to zero address");
        require(amount > 0, "Bank: withdraw amount must be greater than 0");
        require(address(this).balance >= amount, "Bank: insufficient balance");

        (bool success, ) = to.call{value: amount}("");
        require(success, "Bank: transfer failed");

        emit Withdrawal(to, amount);
    }

    /**
     * @dev Change the admin (admin only)
     * @param newAdmin New admin address
     */
    function changeAdmin(address newAdmin) external onlyAdmin {
        require(newAdmin != address(0), "Bank: new admin is zero address");
        address oldAdmin = admin;
        admin = newAdmin;
        emit AdminChanged(oldAdmin, newAdmin);
    }

    /**
     * @dev Get the bank's balance
     */
    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}

