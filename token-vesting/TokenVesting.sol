// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

/// @title TokenVesting - linear vesting with a cliff, for team/investor allocations
/// Demonstrates: time-based release math, cliff handling, partial claims.
contract TokenVesting {
    IERC20 public immutable token;
    address public immutable beneficiary;
    uint256 public immutable start;
    uint256 public immutable cliff;    // seconds before anything unlocks
    uint256 public immutable duration; // total vesting seconds
    uint256 public totalLocked;
    uint256 public released;

    event Released(uint256 amount);

    constructor(address _token, address _beneficiary, uint256 cliffDays, uint256 durationDays, uint256 amount) {
        require(durationDays > 0 && cliffDays <= durationDays, "bad schedule");
        token = IERC20(_token);
        beneficiary = _beneficiary;
        start = block.timestamp;
        cliff = cliffDays * 1 days;
        duration = durationDays * 1 days;
        require(token.transferFrom(msg.sender, address(this), amount), "funding failed");
        totalLocked = amount;
    }

    function vestedNow() public view returns (uint256) {
        if (block.timestamp < start + cliff) return 0;
        if (block.timestamp >= start + duration) return totalLocked;
        return (totalLocked * (block.timestamp - start)) / duration;
    }

    function releasable() public view returns (uint256) {
        return vestedNow() - released;
    }

    function release() external {
        require(msg.sender == beneficiary, "not beneficiary");
        uint256 amt = releasable();
        require(amt > 0, "nothing vested");
        released += amt;
        require(token.transfer(beneficiary, amt), "transfer failed");
        emit Released(amt);
    }
}
