module suishare::jeremy{
    use sui::clock::{Self, Clock};
    use std::string::{Self, String};
    use sui::event;

    const ELoanNotExpired: u64 = 0;
    const ELoanExpired: u64 = 1;
    const ENotRenter: u64 = 3;

    public struct Weapon has key, store {
        id: UID,
        name: string::String,
        power: u64,
    }

    public struct RequestWeaponEvent has copy, drop {
        lender: address,
        renter: address,
        weapon: address,
        duration: u64,
    }

    public struct Loan has key, store {
        id: UID,
        weapon: Weapon,
        lender: address,
        renter: address,
        expiry_timestamp: u64,
        duration: u64,
    }

    public struct AcceptRequestEvent has copy, drop {
        lender: address,
        renter: address,
        weapon_id: address, 
        loan_id: address, 
        duration: u64,
    }

    public struct AutoReturnEvent has copy, drop {
        loan_id: address,
        weapon_id: address,
        lender: address,
        renter: address,
    }

    public fun get_weapon_info(loan: &Loan): (String, u64){
        (loan.weapon.name, loan.weapon.power)
    }

    public fun get_loan_info(loan: &Loan): (address, address, u64, u64) {
        (loan.lender, loan.renter, loan.expiry_timestamp, loan.duration)
    }

    public fun create_weapon(choice: u8, ctx: &mut TxContext): Weapon{
        if(choice == 1u8){
            Weapon{
                id: object::new(ctx),
                name: b"Sword".to_string(),
                power: 100,
            }
        } else if (choice == 2u8){
            Weapon {
                id: object::new(ctx), 
                name: b"Bow".to_string(), 
                power: 80,
            }
        } else {
            Weapon{
                id: object::new(ctx), 
                name: b"Axe".to_string(), 
                power: 120,
            }
        }
    }

    #[allow(lint(self_transfer))]
    public fun mint(choice: u8, ctx: &mut TxContext){
        let weapon = create_weapon(choice, ctx);
        transfer::public_transfer(weapon, ctx.sender());
    }

    public fun request_weapon(lender: address, weapon: address, duration: u64, ctx: &mut TxContext){
        event::emit(RequestWeaponEvent{
            lender: lender,
            renter: tx_context::sender(ctx),
            weapon: weapon,
            duration: duration
        });
    }

    public fun lend_weapon(weapon: Weapon, renter: address, duration: u64, clock: &Clock, ctx: &mut TxContext): Loan{
        let current_time = clock::timestamp_ms(clock);
        let expiry = current_time + duration;
        let weapon_id = object::uid_to_address(&weapon.id);

        let loan = Loan{
            id: object::new(ctx),
            weapon,
            lender: ctx.sender(),
            renter: renter,
            expiry_timestamp: expiry,
            duration
        };

        let loan_id = object::uid_to_address(&loan.id);

        event::emit(AcceptRequestEvent{
            lender: ctx.sender(),
            renter: renter,
            weapon_id: weapon_id,
            loan_id: loan_id,
            duration: duration,
        });

        loan
    }

    public fun is_loan_expired(loan: &Loan, clock: &Clock): bool {
        let current_time = clock::timestamp_ms(clock);
        current_time >= loan.expiry_timestamp
    }

    public fun use_weapon(loan: &Loan, clock: &Clock, ctx: &TxContext): &Weapon{
        assert!(loan.renter == tx_context::sender(ctx), ENotRenter);
        assert!(!is_loan_expired(loan, clock), ELoanExpired);
        &loan.weapon
    }

    public fun auto_return_expired_weapon(loan: Loan, clock: &Clock){
        assert!(is_loan_expired(&loan, clock), ELoanNotExpired);
        

        let loan_id = object::uid_to_address(&loan.id);
        let weapon_id = object::uid_to_address(&loan.weapon.id);
        let lender = loan.lender;
        let renter = loan.renter;

        let Loan{
            id, weapon, lender: loan_lender,
            renter: _,
            expiry_timestamp:_,
            duration: _
        } = loan;

        event::emit(AutoReturnEvent{
            loan_id,
            weapon_id,
            lender,
            renter
        });

        transfer::public_transfer(weapon, loan_lender);
        object::delete(id);
    }

}