#!/usr/bin/env nu

const ledger_path = "~/Code/ledger/main.beancount"

def bq [query: string] {
  bean-query $ledger_path --format csv $query | from csv
}

# Get the nth upcoming payday date string (for internal use)
def next-payday-str [--next] {
  let n = (if $next { 2 } else { 1 })
  let query = $"
    SELECT date
    WHERE account ~ \"Income:Work:Salary\" AND date > TODAY\(\)
    ORDER BY date ASC LIMIT ($n)
  "

  bq $query | get date | last
}

# Get the nth upcoming payday date (1 = next, 2 = the one after, etc.)
export def "ledger next-payday" [--next] {
  next-payday-str --next=$next | into datetime
}

# Balance before next payday (excluding budget accounts)
export def "ledger balance-before-payday" [--next] {
  let next_payday = (next-payday-str --next=$next)

  let balance_query = $"
    SELECT account, sum\(position\) as balance
    WHERE date < ($next_payday)
    AND account ~ \"Assets:Accounts*\"
    AND account != \"Assets:Accounts:Savings\"
  "

  let balance = (
    bq $balance_query
    | insert unit {|r| $r.balance | str trim | split row " " | get 1}
    | update balance {|r| $r.balance | str trim | split row " " | get 0 | into float}
  )

  let totals = ($balance | group-by unit | items {|k, v| {account: "TOTAL", balance: ($v | get balance | math sum), unit: $k}})

  $balance | append $totals
}

# Real checking account balance as of today
export def "ledger checking-balance" [] {
  let today = (date now | format date "%Y-%m-%d")

  let balance_query = $"
    SELECT account, sum\(position\) as balance
    WHERE \(
      account ~ \"Assets:Accounts:Checking\"
      OR account ~ \"Assets:Budget:*\"
    \)
    AND date <= ($today)
  "

  let balance = (
    bq $balance_query
    | insert unit {|r| $r.balance | str trim | split row " " | get 1}
    | update balance {|r| $r.balance | str trim | split row " " | get 0 | into float}
  )

  let totals = ($balance | group-by unit | items {|k, v| {account: "TOTAL", balance: ($v | get balance | math sum), unit: $k}})

  $balance | append $totals
}

# Current savings account balance as of today
export def "ledger savings-balance" [] {
  let today = (date now | format date "%Y-%m-%d")

  let balance_query = $"
    SELECT account, sum\(position\) as balance
    WHERE account ~ \"Assets:Accounts:Savings\"
    AND date <= ($today)
  "

  let balance = (
    bq $balance_query
    | insert unit {|r| $r.balance | str trim | split row " " | get 1}
    | update balance {|r| $r.balance | str trim | split row " " | get 0 | into float}
  )

  let totals = ($balance | group-by unit | items {|k, v| {account: "TOTAL", balance: ($v | get balance | math sum), unit: $k}})

  $balance | append $totals
}

# Receivables before next payday
export def "ledger splitwise" [--next] {
   let next_payday = (next-payday-str --next=$next)

   let transaction_query = $"
     SELECT date, tags, links, narration as description, position as amount, payee
     WHERE date < ($next_payday)
     AND account = \"Assets:Accounts:Receivables:Ayesha\"
   "

   let transactions = (
     bq $transaction_query
     | insert unit {|r| $r.amount | str trim | split row " " | get 1}
     | update amount {|r| $r.amount  | str trim | split row " " | get 0 | into float}
     | update date {|r| $r.date | into datetime }
   )

   # Filter out entries that have been refunded
   # An entry is considered refunded if there's another entry with the same link and one has the "refund" tag
   let refunded_links = (
     $transactions 
     | where ($it.tags | str contains "refund")
     | get links
     | flatten
     | uniq
   )

   let filtered = (
     $transactions 
     | where { |row| not ($row.links in $refunded_links) }
     | select date tags description amount payee unit
   )

   let totals = ($filtered | group-by unit | items {|k, v| {
     description: "TOTAL",
     amount: ($v | get amount | math sum),
     payee: "",
     unit: $k
     date: "",
   }})

   $filtered | sort-by --reverse date | append $totals  
}

# Upcoming bills before next payday
export def "ledger upcoming-bills" [--next] {
  let next_payday = (next-payday-str --next=$next)
  let today = (date now | format date "%Y-%m-%d")

  let bills_query = $"
    SELECT narration, payee, date, sum\(position\) as amount
    WHERE date >= ($today) AND date < ($next_payday)
    AND \"bills\" IN tags
    AND account ~ \"Assets:Accounts:Checking:N26\"
    ORDER BY date
  "

  let bills = (
    bq $bills_query
    | insert unit {|r| $r.amount | str trim | split row " " | get 1}
    | update amount {|r| $r.amount | str trim | split row " " | get 0 | into float}
    | update date {|r| $r.date | into datetime }
  )

  let totals = ($bills | group-by unit | items {|k, v| {
    narration: "TOTAL",
    date: "",
    payee: "",
    amount: ($v | get amount | math sum),
    unit: $k
  }})

  $bills  | sort-by date --reverse | append $totals
}

# Current budget balances (remaining amounts available to spend)
export def "ledger budget-remaining" [] {
  let today = (date now | format date "%Y-%m-%d")

  let budget_query = $"
    SELECT account, sum\(position\) as balance
    WHERE account ~ \"Assets:Budget*\"
    AND date <= ($today)
  "

  let budget = (
    bq $budget_query
    | insert unit {|r| $r.balance | str trim | split row " " | get 1}
    | update balance {|r| $r.balance | str trim | split row " " | get 0 | into float}
  )

  let totals = ($budget | group-by unit | items {|k, v| {account: "TOTAL", balance: ($v | get balance | math sum), unit: $k}})

  $budget | append $totals
}
