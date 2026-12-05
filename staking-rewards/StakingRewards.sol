// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function transfer(address to, uint256 amount) external returns (bool);
}

/// @title StakingRewards - stake a token, earn a pro-rata share of a reward token
/// Demonstrates: reward-per-share accounting (the pattern used by production staking).
contract StakingRewards {
    IERC20 public immutable stakeToken;
    IERC20 public immutable rewardToken;

    uint256 public totalStaked;
    uint256 public accRewardPerShare; // scaled by 1e18
    mapping(address => uint256) public staked;
    mapping(address => uint256) public rewardDebt;
    mapping(address => uint256) public pendingStored;

    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount);
    event Claimed(address indexed user, uint256 amount);
    event RewardsAdded(uint256 amount);

    constructor(address _stakeToken, address _rewardToken) {
        stakeToken = IERC20(_stakeToken);
        rewardToken = IERC20(_rewardToken);
    }

    function _settle(address user) internal {
        uint256 earned = (staked[user] * accRewardPerShare) / 1e18;
        if (earned > rewardDebt[user]) pendingStored[user] += earned - rewardDebt[user];
        rewardDebt[user] = (staked[user] * accRewardPerShare) / 1e18;
    }

    /// Anyone can fund rewards; they are split pro-rata across current stakers.
    function addRewards(uint256 amount) external {
        require(totalStaked > 0, "no stakers");
        require(rewardToken.transferFrom(msg.sender, address(this), amount), "transfer failed");
        accRewardPerShare += (amount * 1e18) / totalStaked;
        emit RewardsAdded(amount);
    }

    function stake(uint256 amount) external {
        require(amount > 0, "zero");
        _settle(msg.sender);
        require(stakeToken.transferFrom(msg.sender, address(this), amount), "transfer failed");
        staked[msg.sender] += amount;
        totalStaked += amount;
        rewardDebt[msg.sender] = (staked[msg.sender] * accRewardPerShare) / 1e18;
        emit Staked(msg.sender, amount);
    }

    function unstake(uint256 amount) external {
        require(staked[msg.sender] >= amount, "insufficient");
        _settle(msg.sender);
        staked[msg.sender] -= amount;
        totalStaked -= amount;
        rewardDebt[msg.sender] = (staked[msg.sender] * accRewardPerShare) / 1e18;
        require(stakeToken.transfer(msg.sender, amount), "transfer failed");
        emit Unstaked(msg.sender, amount);
    }

    function pendingReward(address user) public view returns (uint256) {
        uint256 earned = (staked[user] * accRewardPerShare) / 1e18;
        uint256 extra = earned > rewardDebt[user] ? earned - rewardDebt[user] : 0;
        return pendingStored[user] + extra;
    }

    function claim() external {
        _settle(msg.sender);
        uint256 amt = pendingStored[msg.sender];
        require(amt > 0, "nothing");
        pendingStored[msg.sender] = 0;
        require(rewardToken.transfer(msg.sender, amt), "transfer failed");
        emit Claimed(msg.sender, amt);
    }
}
