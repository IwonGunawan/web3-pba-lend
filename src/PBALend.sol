// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract PBALend{
  struct MarketData {
    address collateralToken;
    address loanToken;
    /**
    bagaimana uint256 bisa me-Refresentasikan type float (karena interesetRate dan LTV bisa komma):
    1e18 = 100%
    1e18 = 1.000.000.000.000.000.000 (angka 0 sebanyak 18)
    example: 
    interestRate 15.5%
    maka, interestRate yang disimpan adalah 1.550.000.000.000.000.000 (155e17)
    lalu, untuk display FE 155e17/1e18 = 15.5%.

    kenapa menggunakan standar 1e18:
    1 ETH = 10¹⁸ wei
    */
    uint256 interestRate;
    uint256 LTV;
    bool isActive;
    address oracle; // oracle berfungsi sebagai jembatan penghubung antar on-chain & off-chain
    uint256 totalDepositShares;
    uint256 totalDepositAssets;
    uint256 totalBorrowShares;
    uint256 totalBorrowAssets;
    uint256 lastAccrueTime;
  }

  struct UserData{
    uint256 depositShares;
    uint256 borrowShares;
    uint256 collateralShares;
  }

  error MarketAlreadyExist();
  error InvalidAmount();

  /**
  dengan menggunakan indexed akan memudahkan blockchain dalam melakukan pencarian
  karena untuk property yang di indexed bisa dijadikan sebagai filter di blockchain log
  */
  event EventCreateMarket(
    address indexed collateralToken,
    address indexed loanToken,
    uint256 interestRate,
    uint256 LTV
  );

  event EventDeposit(
    address indexed collateralToken, 
    address indexed loanToken,
    address indexed user, 
    uint256 amount, 
    uint256 shares
  );

  /**
  kenapa menggunakan bytes32:
  karena untuk menyimpan MarketData, perlu key gabungan antara CollateralToken dan LoanToken.
  maka nanti perlu ada proses untuk generate collateralToken dan loanToken menjadi bytes32
  */
  mapping(bytes32 => MarketData) public MarketDatas;

  mapping(address => mapping(bytes32 => UserData)) public UserDatas;

  
  uint256 public constant PERCENTAGE_DENOMINATOR = 100e16; // 100e16 = 1e18 = 100%

  /**
  kenapa internal: 
  karena function ini hanya digunakan di DALAM CONTRACT dan TURUNAN nya, 
  menggunakan private juga sebenar nya bisa, sehingga hanya bisa di DALAM CONTRACT.
  kenapa pure: 
  pure artinya fungsi murni dan tidak berinteraksi dengan state blockchain, 
  semisal (tidak mengakses storage, msg.sender, block.timestamp, dll
  */
  function _getMarketkey(address collateralToken, address loanToken) internal pure returns(bytes32){
    return keccak256(abi.encodePacked(loanToken, collateralToken)); // loan+collateral => format from teacher
  }

  function createMarket(
    address collateralToken, 
    address loanToken,
    uint256 interestRate,
    uint256 LTV,
    address oracle
  ) external {
    bytes32 marketKey = _getMarketkey(collateralToken, loanToken);

    if(!MarketDatas[marketKey].isActive) revert MarketAlreadyExist();
    if(interestRate > PERCENTAGE_DENOMINATOR) revert InvalidAmount();
    if(LTV > PERCENTAGE_DENOMINATOR) revert InvalidAmount();

    // create instance baru MarketData
    // solidity tidak support shorthand karena solidity bahasa statically typed (tipe ketat)
    MarketDatas[marketKey] = MarketData({
      collateralToken: collateralToken,
      loanToken: loanToken,
      interestRate: interestRate,
      LTV: LTV,
      isActive: true,
      oracle: oracle, 
      totalDepositShares: 0, 
      totalDepositAssets: 0, 
      totalBorrowShares: 0, 
      totalBorrowAssets: 0,
      lastAccrueTime: block.timestamp
    });

    /**
    event adalah mekanisme untuk mencatat log(aktivitas) penting.
    mirip seperti console.log namun data nya disimpan di blockchain log.
    dengan event juga bisa menjadi cara FE mendapatkan respon dari smart contract.
    */
    emit EventCreateMarket(collateralToken, loanToken, interestRate, LTV);
  }

  function lend(address collateralToken, address loanToken, uint256 amount) external {
    bytes32 marketKey = _getMarketkey(collateralToken, loanToken);
    MarketData storage marketData = MarketDatas[marketKey];
    UserData storage userData = UserDatas[msg.sender][marketKey];

    uint256 shares = 0;
    if(marketData.totalDepositShares == 0){
      shares = 0;
    }else{
      shares = amount * marketData.totalDepositShares / marketData.totalDepositAssets;
    }
    
    userData.depositShares += shares;
    marketData.totalDepositShares += shares;
    marketData.totalDepositAssets += amount;

    emit EventDeposit(collateralToken, loanToken, msg.sender, amount, shares);

  }
}