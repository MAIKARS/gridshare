// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Test USDC (6 decimals, anyone can mint, for demo only)
contract MockUSDC is ERC20 {
    constructor() ERC20("Mock USDC", "USDC") {}
    function decimals() public pure override returns (uint8) { return 6; }
    function mint(address to, uint256 amount) external { _mint(to, amount); }
}

contract GridShare {
    IERC20 public immutable usdc;
    uint256 public constant CO2_G_PER_KWH = 400; // grid emission factor used for estimate

    enum Status { Matched, Funded, Settled, Cancelled }

    struct Offer   { address seller; uint256 kwhLeft; uint256 pricePerKwh; bool active; }
    struct Request { address buyer; uint256 kwhWanted; uint256 maxPricePerKwh; bool active; }
    struct Trade {
        uint256 offerId; uint256 requestId;
        address seller;  address buyer;
        uint256 kwh; uint256 pricePerKwh; uint256 deliveredKwh;
        Status status;
    }

    uint256 public offerCount;
    uint256 public requestCount;
    uint256 public tradeCount;
    mapping(uint256 => Offer)   public offers;
    mapping(uint256 => Request) public requests;
    mapping(uint256 => Trade)   public trades;

    uint256 public totalKwhTraded;
    uint256 public totalCo2SavedGrams;
    uint256 public totalUsdcSettled;

    event OfferRegistered(uint256 indexed id, address indexed seller, uint256 kwh, uint256 pricePerKwh);
    event RequestCreated(uint256 indexed id, address indexed buyer, uint256 kwh, uint256 maxPricePerKwh);
    event TradeMatched(uint256 indexed id, uint256 offerId, uint256 requestId, uint256 kwh, uint256 pricePerKwh);
    event TradeFunded(uint256 indexed id, uint256 amount);
    event MeterReading(uint256 indexed id, uint256 deliveredKwh);
    event TradeSettled(uint256 indexed id, uint256 paidToSeller, uint256 refundedToBuyer, uint256 co2SavedGrams);
    event TradeCancelled(uint256 indexed id);

    constructor(address usdcAddress) { usdc = IERC20(usdcAddress); }

    // 1. Seller registers surplus solar energy
    function registerOffer(uint256 kwh, uint256 pricePerKwh) external returns (uint256 id) {
        require(kwh > 0 && pricePerKwh > 0, "Invalid input");
        id = ++offerCount;
        offers[id] = Offer(msg.sender, kwh, pricePerKwh, true);
        emit OfferRegistered(id, msg.sender, kwh, pricePerKwh);
    }

    // 2. Buyer submits a purchase request
    function createRequest(uint256 kwh, uint256 maxPricePerKwh) external returns (uint256 id) {
        require(kwh > 0 && maxPricePerKwh > 0, "Invalid input");
        id = ++requestCount;
        requests[id] = Request(msg.sender, kwh, maxPricePerKwh, true);
        emit RequestCreated(id, msg.sender, kwh, maxPricePerKwh);
    }

    // 3. Match a buyer and a seller (anyone can call, e.g. the AI matcher)
    function matchTrade(uint256 offerId, uint256 requestId) external returns (uint256 id) {
        Offer storage o = offers[offerId];
        Request storage r = requests[requestId];
        require(o.active && r.active, "Not active");
        require(o.pricePerKwh <= r.maxPricePerKwh, "Price too high");

        uint256 kwh = o.kwhLeft < r.kwhWanted ? o.kwhLeft : r.kwhWanted;
        o.kwhLeft -= kwh;
        r.kwhWanted -= kwh;
        if (o.kwhLeft == 0) o.active = false;
        if (r.kwhWanted == 0) r.active = false;

        id = ++tradeCount;
        trades[id] = Trade(offerId, requestId, o.seller, r.buyer, kwh, o.pricePerKwh, 0, Status.Matched);
        emit TradeMatched(id, offerId, requestId, kwh, o.pricePerKwh);
    }

    // 4. Buyer deposits USDC into escrow (approve first)
    function fundTrade(uint256 id) external {
        Trade storage t = trades[id];
        require(t.status == Status.Matched, "Wrong status");
        require(msg.sender == t.buyer, "Only buyer");
        t.status = Status.Funded;
        uint256 amount = t.kwh * t.pricePerKwh;
        require(usdc.transferFrom(msg.sender, address(this), amount), "Deposit failed");
        emit TradeFunded(id, amount);
    }

    // 5 + 6. Seller submits simulated meter reading, contract settles
    function submitMeterReading(uint256 id, uint256 deliveredKwh) external {
        Trade storage t = trades[id];
        require(t.status == Status.Funded, "Not funded");
        require(msg.sender == t.seller, "Only seller");

        uint256 delivered = deliveredKwh > t.kwh ? t.kwh : deliveredKwh;
        t.deliveredKwh = delivered;
        t.status = Status.Settled;
        emit MeterReading(id, delivered);

        uint256 pay = delivered * t.pricePerKwh;
        uint256 refund = (t.kwh - delivered) * t.pricePerKwh;

        // return undelivered energy to the offer
        if (delivered < t.kwh) {
            Offer storage o = offers[t.offerId];
            o.kwhLeft += (t.kwh - delivered);
            o.active = true;
        }

        uint256 co2 = delivered * CO2_G_PER_KWH;
        totalKwhTraded += delivered;
        totalCo2SavedGrams += co2;
        totalUsdcSettled += pay;

        if (pay > 0) require(usdc.transfer(t.seller, pay), "Pay failed");
        if (refund > 0) require(usdc.transfer(t.buyer, refund), "Refund failed");
        emit TradeSettled(id, pay, refund, co2);
    }

    // Cancel a matched trade that was not funded yet
    function cancelTrade(uint256 id) external {
        Trade storage t = trades[id];
        require(t.status == Status.Matched, "Wrong status");
        require(msg.sender == t.buyer || msg.sender == t.seller, "Not party");
        t.status = Status.Cancelled;
        Offer storage o = offers[t.offerId];
        Request storage r = requests[t.requestId];
        o.kwhLeft += t.kwh;  o.active = true;
        r.kwhWanted += t.kwh; r.active = true;
        emit TradeCancelled(id);
    }
}