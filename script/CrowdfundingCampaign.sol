// SPDX-License-Identifier: MIT

pragma solidity ^0.8.27;

contract CrowdFundingCampaign {
    
    enum State{
        Preparing,
        Active,
        Success,
        Failed,
        Closed
    }

    State public state;

    address public immutable owner;
    string public name;
    uint256 public immutable goal;
    uint256 public immutable deadline;
    uint256 public totalRaised;

    mapping(address => uint256) public contributions;

    address[] public contributors;

    event StateChanged(State oldState, State newState);
    event Contribution(address indexed contributor, uint256 amount);
    event Withdrawal(address indexed owner, uint256 amount);
    event Refund(address indexed contributor, uint256 amount);

    modifier onlyOwner() {
        require(msg.sender == owner, "CrowdFundingCampaign: not owner");
        _;
    }

    modifier inState(State _state) {
        require(state == _state, "CrowdFundingCampaign: invalid state");
        _;
    }
    modifier notExpired() {
        require(block.timestamp < deadline, "CrowdFundingCampaign: expired");
        _;
    }

    constructor(address _owner,string memory _name, uint256 _goal, uint256 _durationInDays) {
        require(_owner != address(0), "CrowdFundingCampaign: invalid owner");
        require(bytes(_name).length > 0, "CrowdFundingCampaign: invalid name");
        require(_goal > 0, "CrowdFundingCampaign: invalid goal");
        require(_durationInDays > 0 && _durationInDays <= 90, "CrowdFundingCampaign: invalid duration");

        owner = _owner;
        name = _name;
        goal = _goal;
        deadline = block.timestamp + (_durationInDays * 1 days);
        state = State.Preparing;
    }

    function start() external onlyOwner inState(State.Preparing) {
        state = State.Active;
        emit StateChanged(State.Preparing, State.Active);
    }

    function contribute() external payable inState(State.Active) notExpired() {
        require(msg.value > 0, "CrowdFundingCampaign: invalid amount");
        if (contributions[msg.sender] == 0) {
            contributors.push(msg.sender);
        }
        contributions[msg.sender] += msg.value;
        totalRaised += msg.value;
        emit Contribution(msg.sender, msg.value);
    }

    function finalize() external inState(State.Active) {
        require(block.timestamp >= deadline, "CrowdFundingCampaign: not expired");
        State oldState = state;
        if (totalRaised >= goal) {
            state = State.Success;
        } else {
            state = State.Failed;
        }
        emit StateChanged(oldState, state);
    }

    function withdraw() external onlyOwner inState(State.Success) {
        state = State.Closed;
        uint256 amount = address(this).balance;
        (bool success, ) = owner.call{value: amount}("");
        require(success, "CrowdFundingCampaign: withdrawal failed");
        emit Withdrawal(owner, amount);
        emit StateChanged(State.Success, State.Closed);
    }

    function refund() external inState(State.Failed) {
        uint256 amount = contributions[msg.sender];
        require(amount > 0, "CrowdFundingCampaign: no contribution");
        contributions[msg.sender] = 0;
        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "CrowdFundingCampaign: refund failed");
        emit Refund(msg.sender, amount);
    }

    function getContributors() external view returns (address[] memory) {
        return contributors;
    }

    function getContributorCount() external view returns (uint256) {
        return contributors.length;
    }
    
    function isActive() external view returns (bool) {
        return state == State.Active;
    }

    function getProgress() external view returns (uint256) {
        if (goal == 0)return 0;
        uint256 progress = (totalRaised * 100) / goal;
        return progress > 100 ? 100 : progress;
    }
}