// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title RealEstateEscrow
 * @dev Escrow contract for real estate transactions with multiple verification steps
 */
contract RealEstateEscrow {
    enum State {
        AWAITING_DEPOSIT,
        AWAITING_VERIFICATION,
        AWAITING_DOCUMENTS,
        COMPLETED,
        REFUNDED,
        DISPUTED
    }

    struct Property {
        string propertyId;
        address payable seller;
        address payable buyer;
        uint256 purchasePrice;
        uint256 depositAmount;
        State state;
        bool titleVerified;
        bool documentsSubmitted;
        bool inspectionPassed;
        uint256 createdAt;
        uint256 deadline;
    }

    mapping(uint256 => Property) public properties;
    mapping(address => bool) public verifiedInspectors;
    mapping(address => bool) public verifiedNotaries;

    address public owner;
    uint256 public escrowFeePercent = 1; // 1% fee
    uint256 public propertyCount;

    event EscrowCreated(
        uint256 indexed propertyIndex,
        string propertyId,
        address seller,
        address buyer,
        uint256 price
    );
    event DepositMade(uint256 indexed propertyIndex, uint256 amount);
    event TitleVerified(uint256 indexed propertyIndex);
    event DocumentsSubmitted(uint256 indexed propertyIndex);
    event InspectionCompleted(uint256 indexed propertyIndex, bool passed);
    event PaymentReleased(uint256 indexed propertyIndex, uint256 amount);
    event RefundIssued(uint256 indexed propertyIndex, uint256 amount);
    event DisputeRaised(uint256 indexed propertyIndex, address by);

    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this");
        _;
    }

    modifier onlyBuyer(uint256 _propertyIndex) {
        require(
            msg.sender == properties[_propertyIndex].buyer,
            "Only buyer can call this"
        );
        _;
    }

    modifier onlySeller(uint256 _propertyIndex) {
        require(
            msg.sender == properties[_propertyIndex].seller,
            "Only seller can call this"
        );
        _;
    }

    modifier inState(uint256 _propertyIndex, State _state) {
        require(properties[_propertyIndex].state == _state, "Invalid state");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /**
     * @dev Create a new escrow for a property transaction
     */
    function createEscrow(
        string memory _propertyId,
        address payable _seller,
        address payable _buyer,
        uint256 _purchasePrice,
        uint256 _daysToComplete
    ) external returns (uint256) {
        require(
            _seller != address(0) && _buyer != address(0),
            "Invalid addresses"
        );
        require(_purchasePrice > 0, "Price must be greater than 0");
        require(_seller != _buyer, "Seller and buyer must be different");

        uint256 propertyIndex = propertyCount++;

        properties[propertyIndex] = Property({
            propertyId: _propertyId,
            seller: _seller,
            buyer: _buyer,
            purchasePrice: _purchasePrice,
            depositAmount: 0,
            state: State.AWAITING_DEPOSIT,
            titleVerified: false,
            documentsSubmitted: false,
            inspectionPassed: false,
            createdAt: block.timestamp,
            deadline: block.timestamp + (_daysToComplete * 1 days)
        });

        emit EscrowCreated(
            propertyIndex,
            _propertyId,
            _seller,
            _buyer,
            _purchasePrice
        );
        return propertyIndex;
    }

    /**
     * @dev Buyer deposits funds into escrow
     */
    function deposit(
        uint256 _propertyIndex
    )
        external
        payable
        onlyBuyer(_propertyIndex)
        inState(_propertyIndex, State.AWAITING_DEPOSIT)
    {
        Property storage prop = properties[_propertyIndex];
        require(
            msg.value == prop.purchasePrice,
            "Must deposit exact purchase price"
        );
        require(block.timestamp <= prop.deadline, "Deadline passed");

        prop.depositAmount = msg.value;
        prop.state = State.AWAITING_VERIFICATION;

        emit DepositMade(_propertyIndex, msg.value);
    }

    /**
     * @dev Verify property title (by authorized notary/title company)
     */
    function verifyTitle(
        uint256 _propertyIndex
    ) external inState(_propertyIndex, State.AWAITING_VERIFICATION) {
        require(
            verifiedNotaries[msg.sender] || msg.sender == owner,
            "Not authorized to verify title"
        );

        properties[_propertyIndex].titleVerified = true;
        emit TitleVerified(_propertyIndex);

        checkAndUpdateState(_propertyIndex);
    }

    /**
     * @dev Submit property documents
     */
    function submitDocuments(
        uint256 _propertyIndex
    )
        external
        onlySeller(_propertyIndex)
        inState(_propertyIndex, State.AWAITING_VERIFICATION)
    {
        properties[_propertyIndex].documentsSubmitted = true;
        emit DocumentsSubmitted(_propertyIndex);

        checkAndUpdateState(_propertyIndex);
    }

    /**
     * @dev Complete property inspection
     */
    function completeInspection(
        uint256 _propertyIndex,
        bool _passed
    ) external inState(_propertyIndex, State.AWAITING_VERIFICATION) {
        require(
            verifiedInspectors[msg.sender] || msg.sender == owner,
            "Not authorized inspector"
        );

        properties[_propertyIndex].inspectionPassed = _passed;
        emit InspectionCompleted(_propertyIndex, _passed);

        if (_passed) {
            checkAndUpdateState(_propertyIndex);
        } else {
            properties[_propertyIndex].state = State.DISPUTED;
        }
    }

    /**
     * @dev Check if all conditions are met and update state
     */
    function checkAndUpdateState(uint256 _propertyIndex) private {
        Property storage prop = properties[_propertyIndex];

        if (
            prop.titleVerified &&
            prop.documentsSubmitted &&
            prop.inspectionPassed
        ) {
            prop.state = State.AWAITING_DOCUMENTS;
        }
    }

    /**
     * @dev Buyer confirms all conditions met and releases payment
     */
    function releasePayment(
        uint256 _propertyIndex
    )
        external
        onlyBuyer(_propertyIndex)
        inState(_propertyIndex, State.AWAITING_DOCUMENTS)
    {
        Property storage prop = properties[_propertyIndex];

        uint256 fee = (prop.depositAmount * escrowFeePercent) / 100;
        uint256 sellerAmount = prop.depositAmount - fee;

        prop.state = State.COMPLETED;

        // Transfer funds
        prop.seller.transfer(sellerAmount);
        payable(owner).transfer(fee);

        emit PaymentReleased(_propertyIndex, sellerAmount);
    }

    /**
     * @dev Request refund (if conditions not met or inspection failed)
     */
    function requestRefund(
        uint256 _propertyIndex
    ) external onlyBuyer(_propertyIndex) {
        Property storage prop = properties[_propertyIndex];
        require(
            prop.state == State.DISPUTED ||
                (block.timestamp > prop.deadline &&
                    prop.state != State.COMPLETED),
            "Refund not available"
        );

        uint256 refundAmount = prop.depositAmount;
        prop.depositAmount = 0;
        prop.state = State.REFUNDED;

        prop.buyer.transfer(refundAmount);

        emit RefundIssued(_propertyIndex, refundAmount);
    }

    /**
     * @dev Raise a dispute
     */
    function raiseDispute(uint256 _propertyIndex) external {
        Property storage prop = properties[_propertyIndex];
        require(
            msg.sender == prop.buyer || msg.sender == prop.seller,
            "Only parties can raise dispute"
        );
        require(
            prop.state != State.COMPLETED && prop.state != State.REFUNDED,
            "Cannot dispute completed transaction"
        );

        prop.state = State.DISPUTED;
        emit DisputeRaised(_propertyIndex, msg.sender);
    }

    /**
     * @dev Resolve dispute (owner arbitration)
     */
    function resolveDispute(
        uint256 _propertyIndex,
        bool _releaseToBuyer
    ) external onlyOwner inState(_propertyIndex, State.DISPUTED) {
        Property storage prop = properties[_propertyIndex];
        uint256 amount = prop.depositAmount;
        prop.depositAmount = 0;

        if (_releaseToBuyer) {
            prop.state = State.REFUNDED;
            prop.buyer.transfer(amount);
            emit RefundIssued(_propertyIndex, amount);
        } else {
            prop.state = State.COMPLETED;
            uint256 fee = (amount * escrowFeePercent) / 100;
            uint256 sellerAmount = amount - fee;
            prop.seller.transfer(sellerAmount);
            payable(owner).transfer(fee);
            emit PaymentReleased(_propertyIndex, sellerAmount);
        }
    }

    /**
     * @dev Add verified inspector
     */
    function addInspector(address _inspector) external onlyOwner {
        verifiedInspectors[_inspector] = true;
    }

    /**
     * @dev Add verified notary
     */
    function addNotary(address _notary) external onlyOwner {
        verifiedNotaries[_notary] = true;
    }

    /**
     * @dev Remove inspector
     */
    function removeInspector(address _inspector) external onlyOwner {
        verifiedInspectors[_inspector] = false;
    }

    /**
     * @dev Remove notary
     */
    function removeNotary(address _notary) external onlyOwner {
        verifiedNotaries[_notary] = false;
    }

    /**
     * @dev Update escrow fee
     */
    function updateEscrowFee(uint256 _newFeePercent) external onlyOwner {
        require(_newFeePercent <= 5, "Fee cannot exceed 5%");
        escrowFeePercent = _newFeePercent;
    }

    /**
     * @dev Get property details
     */
    function getPropertyDetails(
        uint256 _propertyIndex
    )
        external
        view
        returns (
            string memory propertyId,
            address seller,
            address buyer,
            uint256 purchasePrice,
            State state,
            bool titleVerified,
            bool documentsSubmitted,
            bool inspectionPassed
        )
    {
        Property memory prop = properties[_propertyIndex];
        return (
            prop.propertyId,
            prop.seller,
            prop.buyer,
            prop.purchasePrice,
            prop.state,
            prop.titleVerified,
            prop.documentsSubmitted,
            prop.inspectionPassed
        );
    }
}
