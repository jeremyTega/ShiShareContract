#[test_only]
module suishare::jeremy_tests {
    use sui::test_scenario::{Self as test};
    use sui::clock;
    use sui::transfer;

    use suishare::jeremy::{Self, Weapon, Loan};

    const LENDER: address = @0xa11ce;
    const RENTER: address = @0xb0b;

    #[test]
    fun test_lending_workflow() {
        let mut scenario = test::begin(LENDER);
        let mut clock = clock::create_for_testing(scenario.ctx());
        let loan_duration = 3000u64;

        // Mint weapon for lender
        jeremy::mint(1, scenario.ctx());
        scenario.next_tx(LENDER);
        
        // Take the weapon that was minted
        let weapon = scenario.take_from_sender<Weapon>();
        
        // Create loan and transfer it to lender
        let loan = jeremy::lend_weapon(weapon, RENTER, loan_duration, &clock, scenario.ctx());
        transfer::public_transfer(loan, LENDER);
        
        // Move to next transaction to access the loan
        scenario.next_tx(LENDER);
        let loan = scenario.take_from_sender<Loan>();
        
        // Verify loan info
        let (lender, renter, _expiry_time, duration) = jeremy::get_loan_info(&loan);
        assert!(lender == LENDER, 0);
        assert!(renter == RENTER, 1);
        assert!(duration == loan_duration, 2);
        
        // Test weapon usage by renter
        scenario.next_tx(RENTER);
        // Note: We can't actually transfer the loan to renter in this test setup
        // because the loan was transferred to LENDER above
        
        // Fast forward time to expire the loan
        clock::increment_for_testing(&mut clock, loan_duration + 500);
        
        // Verify loan is expired
        assert!(jeremy::is_loan_expired(&loan, &clock), 3);
        
        // Auto return the expired weapon
        jeremy::auto_return_expired_weapon(loan, &clock);
        
        // Verify weapon was returned to lender
        scenario.next_tx(LENDER);
        let returned_weapon = scenario.take_from_sender<Weapon>();
        let (name, power) = jeremy::get_weapon_info_direct(&returned_weapon);
        assert!(name == std::string::utf8(b"Sword"), 4);
        assert!(power == 100, 5);
        
        // Clean up
        transfer::public_transfer(returned_weapon, LENDER);
        clock::destroy_for_testing(clock);
        scenario.end();
    }

    #[test]
    fun test_weapon_creation() {
        let mut scenario = test::begin(LENDER);
        
        // Test creating different weapon types
        jeremy::mint(1, scenario.ctx()); // Sword
        jeremy::mint(2, scenario.ctx()); // Bow  
        jeremy::mint(3, scenario.ctx()); // Axe
        
        scenario.next_tx(LENDER);
        let sword = scenario.take_from_sender<Weapon>();
        let bow = scenario.take_from_sender<Weapon>();
        let axe = scenario.take_from_sender<Weapon>();
        
        // Verify weapon properties (you'll need to add a getter function)
        // Clean up
        transfer::public_transfer(sword, LENDER);
        transfer::public_transfer(bow, LENDER);
        transfer::public_transfer(axe, LENDER);
        
        scenario.end();
    }

    #[test] 
    fun test_request_weapon_event() {
        let mut scenario = test::begin(RENTER);
        
        jeremy::request_weapon(LENDER, @0x123, 1000, scenario.ctx());
        
        scenario.end();
    }

    #[test]
    #[expected_failure(abort_code = jeremy::ELoanExpired)]
    fun test_use_expired_weapon() {
        let mut scenario = test::begin(LENDER);
        let mut clock = clock::create_for_testing(scenario.ctx());
        let loan_duration = 1000u64;

        // Create and lend weapon
        jeremy::mint(1, scenario.ctx());
        scenario.next_tx(LENDER);
        let weapon = scenario.take_from_sender<Weapon>();
        let loan = jeremy::lend_weapon(weapon, RENTER, loan_duration, &clock, scenario.ctx());
        
        // Fast forward past expiry
        clock::increment_for_testing(&mut clock, loan_duration + 100);
        
        // This should fail because loan is expired
        scenario.next_tx(RENTER);
        jeremy::use_weapon(&loan, &clock, scenario.ctx());
        
        // Clean up
        jeremy::auto_return_expired_weapon(loan, &clock);
        clock::destroy_for_testing(clock);
        scenario.end();
    }
}