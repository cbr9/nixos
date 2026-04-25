---
name: beancount-finance
description: Beancount Ledger System
---
# Beancount Double-Entry Accounting System Skill

## Overview

Beancount is a command-line double-entry bookkeeping system written in Python. It enables users to track financial transactions using plain text files and extract comprehensive reports from the data. The core principle is based on the **double-entry method**: every financial transaction must balance across multiple accounts.

This skill guide provides comprehensive understanding of the Beancount double-entry accounting system, its philosophy, mechanics, and practical implementation.

---

## Part 1: Double-Entry Accounting Fundamentals

### 1.1 Core Principle

The fundamental rule of double-entry bookkeeping:

**The sum of all postings in a transaction must equal zero.**

This is non-negotiable and underpins the entire accounting equation.

### 1.2 What is an Account?

An **account** is a container that holds quantities of commodities (currencies, stocks, etc.) and tracks changes over time. Each account:

- Has a unique name (e.g., `Assets:Checking`, `Expenses:Restaurant`)
- Maintains a **balance** at any point in time (the accumulated sum of all postings)
- Can be credited (money in) or debited (money out)
- Starts with zero balance unless explicitly initialized

### 1.3 Single-Entry vs. Double-Entry

**Single-Entry Method:**
- Only one side of a transaction is recorded
- Example: "Spent $79 on restaurant" → category the expense
- Problem: Requires manual categorization; lacks built-in error checking

**Double-Entry Method:**
- Both sides of every transaction are recorded
- Example: "$79 removed from Checking account, $79 added to Restaurant expenses account"
- Benefit: Natural error checking (if sides don't balance, something is wrong)

### 1.4 Transactions and Postings

A **transaction** is a container holding:
- **Date**: The date the transaction occurs (ISO 8601 format: YYYY-MM-DD)
- **Flag**: Status indicator (`*` for complete, `!` for incomplete/needs review)
- **Payee**: (Optional) External entity involved (e.g., "Cafe Mogador")
- **Narration**: (Optional) Description of the transaction
- **Postings**: List of account changes (at least 2, but can be more)

A **posting** records a change to an account and includes:
- Account name
- Amount and currency
- Optional cost basis (for commodities held at cost)
- Optional conversion price
- Optional metadata

Example transaction:
```
2014-05-05 * "Cafe Mogador" "Lamb tagine with wine"
  Liabilities:CreditCard:CapitalOne   -37.45 USD
  Expenses:Restaurant                   37.45 USD
```

The sum of amounts: -37.45 + 37.45 = 0 ✓

---

## Part 2: Account Types and Classification

All accounts must be classified into one of five types. Classification determines:
- Whether the account's **balance** or **changes** are important
- The normal sign of the balance

### 2.1 Assets (`Assets:...`)

- **Represents**: Something the owner has (positive values normally)
- **Balance matters**: At a point in time (balance sheet account)
- **Normal balance**: Positive (+)
- **Examples**: 
  - `Assets:Checking` (bank account)
  - `Assets:Cash` (cash in wallet)
  - `Assets:Investments:Stocks` (stock holdings)
  - `Assets:RealEstate:House` (home value)

### 2.2 Liabilities (`Liabilities:...`)

- **Represents**: Something the owner owes (negative values normally)
- **Balance matters**: At a point in time (balance sheet account)
- **Normal balance**: Negative (-)
- **Examples**:
  - `Liabilities:CreditCard` (credit card debt)
  - `Liabilities:Mortgage` (home loan)
  - `Liabilities:CarLoan` (auto loan)

### 2.3 Income (`Income:...`)

- **Represents**: Something the owner gave away to receive something (negative values normally)
- **Balance matters**: Over a period (income statement account)
- **Normal balance**: Negative (-)
- **Examples**:
  - `Income:Salary` (gross salary earned)
  - `Income:Dividends` (investment dividends)
  - `Income:InterestIncome` (interest earned)
  - `Income:GiftReceived` (monetary gifts)

### 2.4 Expenses (`Expenses:...`)

- **Represents**: Something the owner received/consumed (positive values normally)
- **Balance matters**: Over a period (income statement account)
- **Normal balance**: Positive (+)
- **Examples**:
  - `Expenses:Food:Restaurant` (dining out)
  - `Expenses:Utilities` (electricity, water)
  - `Expenses:Taxes:Federal` (federal taxes withheld)
  - `Expenses:Rent` (monthly rent)

### 2.5 Equity (`Equity:...`)

- **Represents**: Owner's stake/net worth (negative values normally)
- **Balance matters**: At a point in time (balance sheet account)
- **Normal balance**: Negative (-)
- **Special types**:
  - `Equity:Opening-Balances`: Initialize accounts with starting balances
  - `Equity:Retained-Earnings`: Accumulated profits/losses from past periods
  - `Equity:Current-Earnings`: Net income for the current reporting period

### 2.6 Account Hierarchy

Account names use colons (`:`) to create a hierarchy:

```
Assets:US:BofA:Checking
Assets:US:BofA:Savings
Assets:US:Vanguard:ITOT
Assets:Receivables
```

Creates a tree:
```
Assets/
├── Receivables
└── US/
    ├── BofA/
    │   ├── Checking
    │   └── Savings
    └── Vanguard/
        └── ITOT
```

Parent accounts can be used in reporting to aggregate child accounts.

---

## Part 3: Sign Convention (Not Debits & Credits)

Beancount uses **signed values** instead of the traditional debit/credit terminology, making it simpler and more consistent:

| Account Type | Normal Balance | Posting Sign Interpretation |
|---|---|---|
| Assets | + | Positive = increase, Negative = decrease |
| Liabilities | - | Negative = increase debt, Positive = decrease debt |
| Income | - | Negative = money earned, Positive = refunds/reductions |
| Expenses | + | Positive = money spent, Negative = refunds/credits |
| Equity | - | Negative = increase ownership, Positive = decrease ownership |

**Key insight**: Income, Liabilities, and Equity accounts appear negative because we record them from the owner's perspective. A negative balance doesn't mean "zero or below zero"; it's just the owner's perspective.

Example:
- Credit card statement shows: "You owe $500"
- Beancount records: `Liabilities:CreditCard = -500 USD`
- This is correct! The negative sign represents "money owed"

---

## Part 4: Key Financial Reports

### 4.1 Trial Balance

Lists all account names and their balances at a point in time. The sum of all balances must equal zero (consequence of double-entry rule).

### 4.2 Income Statement

Shows changes over a specific period:
- Lists Income and Expenses accounts
- Calculates **Net Income** = sum of all income + sum of all expenses
- Positive net income = profit; negative = loss

### 4.3 Balance Sheet

Shows financial position at a specific date:
- Lists Assets, Liabilities, and Equity accounts
- **Fundamental equation**: Assets + Liabilities + Equity = 0
- Rearranged: Assets = -(Liabilities + Equity) or Net Worth = Assets - Liabilities

### 4.4 Clearing and Period Reporting

To generate meaningful income statements:
1. **Clear** income statement accounts (move balances to Equity:Current-Earnings)
2. This zeros out Income/Expenses from previous periods
3. Only current period transactions remain

---

## Part 5: Beancount Language Syntax

### 5.1 Basic Syntax Rules

- **Dates**: ISO 8601 format only (YYYY-MM-DD)
- **Currencies**: All-caps, letters/numbers/underscore/dash (e.g., `USD`, `EUR`, `MSFT`)
- **Account names**: Type + colon-separated components; each starts with capital letter or number
- **Strings**: Enclosed in double quotes
- **Comments**: Text after `;` is ignored
- **No currency symbols**: Use `USD`, not `$`

### 5.2 Directives

Beancount files consist mainly of **directives** (entries), each with a date and type:

#### Open Directive

Declares that an account is active and can accept postings:

```
2014-05-01 open Assets:Checking USD
2014-05-01 open Expenses:Restaurant
2014-05-01 open Liabilities:CreditCard USD,CAD  ; Multiple currencies
```

- Must precede the first posting to that account (by date, not file order)
- Can specify allowed currencies (optional constraint)
- Optional booking method (STRICT, NONE, FIFO, LIFO)

#### Close Directive

Declares that an account is no longer active:

```
2016-11-28 close Liabilities:CreditCard:CapitalOne
```

- Prevents future postings to the account
- Helps clean up reports (closed accounts can be filtered out)

#### Transaction Directive

Records a financial transaction with multiple postings:

```
2014-05-05 * "Cafe Mogador" "Lamb tagine"
  Liabilities:CreditCard:CapitalOne   -37.45 USD
  Expenses:Restaurant                   37.45 USD
```

**Full format:**
```
YYYY-MM-DD [txn|Flag] [[Payee] Narration]
  Account    Amount [{Cost}] [@ Price]
  Account    Amount [{Cost}] [@ Price]
  ...
```

**Flags:**
- `*`: Complete transaction, amounts verified
- `!`: Incomplete/needs review
- `?`: Query/unknown status

#### Balance Assertion

Verifies account balance at a specific date:

```
2014-07-01 balance Assets:Checking   1256.35 USD
```

- Beancount calculates the balance from all postings up to this date
- Errors if actual balance doesn't match declared balance
- Essential for reconciliation with bank statements

#### Pad Directive

Automatically synthesizes a transaction to reach a target balance:

```
2000-05-28 pad Assets:Checking Equity:Opening-Balances
2014-07-01 balance Assets:Checking   1256.35 USD
```

- First transaction (pad) is filled in automatically
- Useful when starting with accounts that already have history
- The pad amount is calculated to make the next balance assertion pass

#### Commodity Directive

Declares and documents a currency/commodity:

```
2012-01-01 commodity HOOL
  name: "Hooli Corporation Class C Shares"
  asset-class: "stock"
```

- Optional (currencies work without declaration)
- Purpose: Attach metadata for plugins/reporting

#### Price Directive

Records historical exchange rates or commodity prices:

```
2014-02-11 price USD   1.09 CAD     ; 1 USD = 1.09 CAD on this date
2014-02-11 price MSFT  184.50 USD   ; MSFT stock price
```

- Used for valuing investments and multi-currency transactions
- Automatically extracted from transaction prices

#### Note, Event, and Other Directives

- `Note`: Attach descriptive comments to accounts
- `Event`: Record accounting events (e.g., location changes)
- `Document`: Attach document files to accounts
- `Custom`: User-defined extensions

### 5.3 Transaction Details: Costs and Prices

#### Cost Basis (Curly Braces)

Used when holding commodities at a specific acquisition cost:

```
2014-02-11 * "Bought shares"
  Assets:Investments:Stocks   10 MSFT {84.50 USD}
  Assets:Cash                       -845.00 USD
```

- Records that 10 MSFT shares were acquired at $84.50 each
- When selling, you can specify which lots to sell (by cost, date, or label)
- Enables automatic capital gains calculation

#### Price (@ syntax)

Used for currency conversion or recording sale prices:

```
2014-03-15 * "Sold shares"
  Assets:Stocks        -10 MSFT {84.50 USD} @ 95.00 USD
  Assets:Cash           950.00 USD
  Income:CapitalGains   -105.00 USD
```

**Weight rule for balancing:**
1. No cost/price: Use the amount as-is
2. Only price (`@`): Multiply amount × price
3. Only cost (`{}`): Multiply amount × cost
4. Both cost and price: Use cost (price ignored for balancing)

#### Amount Interpolation

Beancount can calculate missing amounts:

```
2014-05-05 * "Payment"
  Assets:Checking    -400.00 USD
  Liabilities:CreditCard              ; Amount calculated automatically
```

- Only one posting per transaction can be missing
- Amount is calculated to make transaction balance to zero

### 5.4 Metadata

Key-value pairs attached to transactions or postings:

```
2014-05-05 * "Dinner" #berlin-trip
  invoice-id: "123456"
  location: "Berlin"
  Assets:Cash        -50 USD
    receipt-id: "ABC123"
  Expenses:Restaurants
```

- Can filter/search transactions by metadata
- Metadata is preserved and queryable

### 5.5 Tags and Links

**Tags** (`#`): Group related transactions
```
#berlin-trip-2014
#project-alpha
```

**Links** (`^`): Connect multi-transaction events (e.g., invoice payment)
```
2014-02-05 * "Invoice"
  ^invoice-123
  ...

2014-02-20 * "Payment"
  ^invoice-123
  ...
```

---

## Part 6: Practical File Organization

### 6.1 File Structure

```beancount
;; -*- mode: beancount; coding: utf-8; -*-

; Options and configuration
option "title" "Personal Ledger"
option "operating_currency" "USD"
option "operating_currency" "CAD"

; === ACCOUNTS & INITIALIZATION ===
2000-01-01 open Assets:Checking USD
2000-01-01 open Assets:Savings USD
2000-01-01 open Liabilities:CreditCard USD
2000-01-01 open Income:Salary USD
2000-01-01 open Expenses:Food:Restaurant
2000-01-01 open Equity:Opening-Balances

; === INITIALIZE BALANCES ===
2000-01-01 pad Assets:Checking Equity:Opening-Balances
2000-01-02 balance Assets:Checking   5000.00 USD

; === TRANSACTIONS ===
2014-05-05 * "Cafe Mogador"
  Liabilities:CreditCard   -37.45 USD
  Expenses:Food:Restaurant

; ... more transactions ...
```

### 6.2 Naming Conventions

**Country-Institution Convention:**
```
Assets:US:BofA:Checking         ; Type:Country:Institution:Account
Assets:US:BofA:Savings
Assets:CA:RBC:CreditCard

Income:US:BofA:Interest
Expenses:Food:Restaurant        ; Categories don't use institution
Expenses:Utilities:Electric
```

### 6.3 De-duping

When importing from multiple sources, avoid duplicates:

```
; Merging two sides of a transaction from different imports:
2014-06-10 * "AMEX EPAYMENT"
  Liabilities:Amex:Platinum        923.24 USD
  Assets:Checking                  -923.24 USD
```

Mark unmerged posts with `!` flag until both sides are found.

---

## Part 7: Validation and Balance Checking

### 7.1 Balance Assertions

```
2014-07-01 balance Assets:Checking   1256.35 USD
2014-07-31 balance Assets:Checking   2150.47 USD
```

- Automatically calculated based on all postings before assertion date
- Errors if calculated balance ≠ declared balance
- Should match bank/institution statements

### 7.2 Tolerance and Precision

Beancount allows small imprecisions in balance checks due to rounding:

- Inferred from amounts in transactions
- Default tolerance: ~0.01 for most currencies
- Customizable per account or globally

### 7.3 Tools for Validation

- `bean-check`: Validates syntax and balance assertions
- `bean-query`: Interactive query tool for inspecting data
- `bean-web`: Web interface for reports and verification

---

## Part 8: Advanced Topics

### 8.1 Inventory and Lot Matching

When selling commodities held at cost:

```
; Purchase at different times/costs:
2014-02-11 * "Bought" 
  Assets:Stocks   20 MSFT {100.00 USD}

2014-03-22 * "Bought"
  Assets:Stocks   15 MSFT {110.00 USD}

; Sale with specific lot matching:
2014-05-01 * "Sold"
  Assets:Stocks   -20 MSFT {100.00 USD}  ; Specify exact cost
  Assets:Cash                1979.00 USD

; Or by date:
2014-05-01 * "Sold"
  Assets:Stocks   -20 MSFT {2014-02-11}  ; Specify by acquisition date
  Assets:Cash             1979.00 USD
```

- Booking method: STRICT (default, requires exact match), FIFO, LIFO
- Enables tax-loss harvesting and capital gains control

### 8.2 Multi-Currency Transactions

```
2014-03-15 * "Transfer to Canada"
  Assets:US:BofA:Checking    -400.00 USD @ 1.09 CAD
  Assets:CA:RBC:Checking       436.00 CAD
```

### 8.3 Plugins

Beancount supports Python plugins to automate operations:

```
plugin "beancount.plugins.auto_accounts"

; Plugins can:
; - Automatically create accounts
; - Transform transactions
; - Generate entries
; - Validate custom rules
```

---

## Part 9: Accounting Equations

### 9.1 The Fundamental Equation

In signed notation (Beancount style):

```
Assets + Liabilities + Equity + Expenses + Income = 0
```

Why? Because each transaction balances to zero, all transactions combined must sum to zero.

### 9.2 Net Income

```
Net Income = Expenses + Income

; After clearing:
Net Income = X + I

; If positive → profit; if negative → loss
```

### 9.3 Balance Sheet Equation (Cleared Income)

```
Assets + Liabilities + Equity' = 0

; Where Equity' = Equity + Net Income
```

Rearranged (with sign adjustments for reporting):

```
Assets = Liabilities + Equity
Net Worth = Assets - Liabilities
```

---

## Part 10: Best Practices

### 10.1 File Organization

- Start with a single file (easier to manage)
- Use sections for different real-world accounts
- Add headers with org-mode syntax for navigation

### 10.2 Account Naming

- Use hierarchies to enable aggregation reporting
- Balance specificity (enough detail vs. clutter)
- Personal preference: many accounts (700+) vs. minimal accounts with tags

### 10.3 Regular Reconciliation

- Add balance assertions after every import
- Match statements monthly or weekly
- Helps catch errors quickly while memory is fresh

### 10.4 Metadata Usage

- Use tags for project/trip tracking
- Use links for invoice-payment relationships
- Use transaction metadata for custom categorization

### 10.5 Currency Handling

- Specify currencies on all amounts
- Declare allowed currencies for accounts
- Use price directives to maintain historical rates

### 10.6 Cost Basis and Investments

- Always use cost basis `{}` for stock purchases
- Specify booking method for accounts with multiple lots
- Document capital gains sales separately

### 10.7 Data Entry

- Be consistent with formatting
- Use meaningful payees and narrations
- Flag uncertain transactions with `!`
- Clean up flags as transactions are verified

---

## Part 11: Common Patterns

### 11.1 Monthly Salary

```
2014-03-19 * "Acme Corp" "Bi-monthly salary"
  Assets:Checking                3062.68 USD    ; Net salary
  Income:Salary                 -4615.38 USD    ; Gross salary
  Expenses:Taxes:Federal          920.53 USD    ; Federal withholding
  Expenses:Taxes:SocSec           286.15 USD    ; Social security
  Expenses:Taxes:Medicare          66.92 USD    ; Medicare
```

### 11.2 Credit Card Payment

```
2014-06-10 * "Pay credit card"
  Assets:Checking              -923.24 USD
  Liabilities:CreditCard         923.24 USD
```

### 11.3 Stock Purchase and Sale

```
; Buy
2014-02-11 * "Buy shares"
  Assets:Brokerage:MSFT    20 MSFT {84.50 USD}
  Assets:Brokerage:Cash            -1690.00 USD

; Sell (with capital gains)
2014-07-11 * "Sell shares"
  Assets:Brokerage:MSFT   -20 MSFT {84.50 USD} @ 100.00 USD
  Assets:Brokerage:Cash             2000.00 USD
  Income:CapitalGains               -310.00 USD    ; 20 × (100-84.50)
```

### 11.4 Shared Expenses

```
2014-05-15 * "Dinner with friend" #expense-split
  Expenses:Dining:Restaurant         80.00 USD
    person: "Alice and Bob"
  Assets:Cash:PersonalWallet        -40.00 USD
    person: "Alice"
  Assets:Receivable:Bob:Bob          -40.00 USD
    person: "Bob (owes)"
```

### 11.5 Account Initialization

```
; Pad to bring account to opening balance
2000-01-01 pad Assets:Checking Equity:Opening-Balances

; First transaction sets the actual balance
2000-01-01 balance Assets:Checking   5000.00 USD
```

---

## Part 12: Querying and Reporting

### 12.1 Bean-Query

Interactive SQL-like interface:

```bash
bean-query myfile.beancount

# In the query shell:
SELECT account, SUM(position) WHERE account ~ 'Assets:.*'
SELECT narration, SUM(position) WHERE year=2014
```

### 12.2 Common Reports

**Trial Balance:**
```
SELECT account, SUM(position) GROUP BY account
```

**Income Statement (monthly):**
```
SELECT account, SUM(position) 
WHERE account ~ 'Income:.*|Expenses:.*' AND year=2014 AND month=6
```

**Balance Sheet:**
```
SELECT account, SUM(position)
WHERE account ~ 'Assets:.*|Liabilities:.*'
```

### 12.3 Web Interface

```bash
bean-web myfile.beancount
# Opens http://localhost:8080
```

Provides:
- Charts and graphs
- Account drill-downs
- Transaction journal
- Balance tracking

---

## Part 13: Examples

### 13.1 Complete Simple Ledger

```beancount
option "title" "Alice's Personal Ledger"
option "operating_currency" "USD"

; ===== ACCOUNTS =====
2000-01-01 open Assets:Checking USD
2000-01-01 open Liabilities:CreditCard USD
2000-01-01 open Income:Salary USD
2000-01-01 open Expenses:Food:Restaurant
2000-01-01 open Expenses:Utilities
2000-01-01 open Equity:Opening-Balances

; ===== INITIALIZATION =====
2000-01-01 pad Assets:Checking Equity:Opening-Balances
2000-01-01 balance Assets:Checking   1000.00 USD

; ===== TRANSACTIONS =====

2014-01-15 * "Acme Corp" "January Salary"
  Assets:Checking              2500.00 USD
  Income:Salary               -2500.00 USD

2014-01-20 * "Electric Company"
  Expenses:Utilities             120.00 USD
  Liabilities:CreditCard        -120.00 USD

2014-01-25 * "Restaurant"
  Expenses:Food:Restaurant        45.00 USD
  Liabilities:CreditCard         -45.00 USD

2014-01-31 * "Pay Credit Card"
  Liabilities:CreditCard         165.00 USD
  Assets:Checking               -165.00 USD

; Balance check
2014-02-01 balance Assets:Checking   3335.00 USD
```

### 13.2 Investment Tracking

```beancount
2014-02-11 * "Initial stock purchase"
  Assets:Brokerage:Stocks   100 VTSAX {50.00 USD}
  Assets:Brokerage:Cash            -5000.00 USD

2014-03-15 * "Dividend payment"
  Assets:Brokerage:Cash        50.00 USD
  Income:Dividends           -50.00 USD

2014-06-20 * "Partial sale with capital gain"
  Assets:Brokerage:Stocks   -50 VTSAX {50.00 USD} @ 55.00 USD
  Assets:Brokerage:Cash            2750.00 USD
  Income:CapitalGains           -250.00 USD
```

---

## Summary

Beancount implements double-entry bookkeeping through:

1. **Fundamental rule**: Every transaction must balance (sum = 0)
2. **Account types**: Assets, Liabilities, Income, Expenses, Equity
3. **Sign convention**: Each type has a normal balance sign
4. **Plain-text format**: Human-readable, version-control-friendly
5. **Comprehensive validation**: Balance assertions catch errors
6. **Rich reporting**: Generate income statements, balance sheets, trial balances
7. **Multi-currency support**: Handle multiple currencies and commodities naturally
8. **Cost tracking**: Maintain cost basis for investments and tax calculations

The beauty of Beancount is that it enforces correctness through the double-entry rule itself—if transactions don't balance, the file is invalid. This catches data-entry errors immediately and naturally creates a verified, auditable record of financial activity.

---

## Resources

- Official documentation: https://beancount.github.io/docs/
- GitHub repository: https://github.com/beancount/beancount
- Mailing list: https://groups.google.com/forum/#!forum/beancount
- Plain-text accounting: http://plaintextaccounting.org/
