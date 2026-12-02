# DigiLibrary

DigiLibrary is a corporate digital library built on Salesforce. Employees can search the catalog, borrow books and return them. Available copies are kept up to date automatically.

The core is written in Apex, with a Lightning Web Component as the interface.

## Features

- **Search** books by title or author, using SOSL.
- **View book details**, including available and total copies.
- **Request a loan** for a Contact (the borrower). A loan is only registered if a copy is available. Otherwise the user sees: _"No copies of this book are available."_
- **Return a book.** The loan is kept as history, its end date is set, and the copy becomes available again.
- **Inventory stays correct** however a loan is saved: from the component, the Loans tab, an import or Apex.

## How it works

```
librarySearch (LWC)
      │
LibraryController ── turns errors into messages the component can show
      │
LibraryService ───── business rules: search, loan, return
      │
LibrarySelector ──── all SOQL and SOSL queries

Library_Book_Loan__c
      │
LibraryBookTrigger ─── one line: calls the handler
      │
LibraryBookTriggerHandler ── keeps Available_Copies__c and Loan_End_Date__c correct
```

### Inventory rules

A loan holds one copy of its book until it is **Returned** or **deleted**.

| Event on a loan                   | Available copies                      |
| --------------------------------- | ------------------------------------- |
| Registered                        | −1, or blocked if none are available  |
| Returned (status set to Returned) | +1, and Loan End Date is set to today |
| Deleted (if not yet returned)     | +1                                    |
| Reopened or restored              | −1, or blocked if none are available  |
| Moved to another book             | +1 on the old book, −1 on the new one |

Availability is checked in two places:

- `LibraryService.loanBook` throws `NoAvailableCopiesException`, so callers get a specific error type.
- The trigger blocks every other way of saving a loan.

Books are locked while their count changes, so two people can't take the last copy at the same time.

## Data model

**Library Book** (`Library_Book__c`)

| Field                 | Type             | Notes                                    |
| --------------------- | ---------------- | ---------------------------------------- |
| `Title__c`            | Text             |                                          |
| `Author__c`           | Text             |                                          |
| `Total_Copies__c`     | Number           |                                          |
| `Available_Copies__c` | Number, required | Defaults to 0; maintained by the trigger |

**Library Book Loan** (`Library_Book_Loan__c`)

| Field                | Type                     | Notes                                 |
| -------------------- | ------------------------ | ------------------------------------- |
| `Borrower__c`        | Lookup (Contact)         |                                       |
| `Book__c`            | Lookup (Library_Book__c) |                                       |
| `Loan_Start_Date__c` | Date                     | Set to today when a loan is requested |
| `Loan_End_Date__c`   | Date                     | The date the book was returned        |
| `Status__c`          | Picklist                 | Active (default), Overdue, Returned   |

Books and Contacts can't be deleted while they have loans, so the borrowing history is kept.

## Components

| Type           | Name                         | Purpose                                                   |
| -------------- | ---------------------------- | --------------------------------------------------------- |
| Trigger        | `LibraryBookTrigger`         | Entry point for all loan events                           |
| Apex class     | `LibraryBookTriggerHandler`  | Inventory and end date logic; `bypass` switch to skip it  |
| Apex class     | `LibraryService`             | `searchBooks`, `loanBook`, `getOpenLoans`, `returnBook`   |
| Apex class     | `LibrarySelector`            | All queries                                               |
| Apex class     | `LibraryController`          | `@AuraEnabled` methods for the component                  |
| Apex class     | `LibraryConstants`           | Status values                                             |
| Apex class     | `NoAvailableCopiesException` | Thrown when no copies are available                       |
| LWC            | `librarySearch`              | **Borrow** and **Return** tabs                            |
| Lightning app  | `DigiLibrary`                | Library Search, Library Books and Library Book Loans tabs |
| Permission set | `Library_Book_Access`        | Access to the app, objects, fields and classes            |

## Setup

Requires the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) and an authorized org.

1. Deploy the source:
   ```
   sf project deploy start -d force-app -o <org-alias>
   ```
2. Assign the permission set to each user, including yourself:
   ```
   sf org assign permset -n Library_Book_Access -o <org-alias>
   ```
3. Open **App Launcher → DigiLibrary**.
4. In **Library Books**, add books. Set Available Copies to the same value as Total Copies.
5. Make sure the borrowers exist as Contacts.

New books can take a short while to appear in search, because SOSL relies on Salesforce's search index.

## Tests

43 tests cover positive and negative scenarios for each class, with **100% coverage**. All data is created by `LibraryTestDataFactory`, without `SeeAllData`.

| Test class                      | Covers                                                |
| ------------------------------- | ----------------------------------------------------- |
| `LibraryBookTriggerHandlerTest` | Trigger and handler, including a 200-loan bulk insert |
| `LibraryServiceTest`            | Service, including a user without library access      |
| `LibraryControllerTest`         | Controller and error messages                         |
| `LibrarySelectorTest`           | Queries                                               |

Run them with:

```
sf apex run test -o <org-alias> -n LibraryServiceTest -n LibrarySelectorTest -n LibraryControllerTest -n LibraryBookTriggerHandlerTest --code-coverage --wait 20
```

The tests need the **Standard User** profile and the `Library_Book_Access` permission set in the org.

## Design notes

- **Borrowers are Contacts.** A Salesforce user registers loans on their behalf. The user who did so is recorded in the loan's Created By field.
- **Returning instead of deleting.** Returning a loan keeps the borrowing history. Deleting a loan also restores its copy, but removes the history.
- **Access.** Search and loan creation respect the user's permissions. Changes to copy counts run in system mode, so borrowers don't need edit access to books.

## Known limitations

- **Search matches the book number too.** SOSL can't be limited to specific custom fields, so a search for a book number such as `BK-00001` also finds that book.
- **Overdue is not automatic.** The Overdue status exists, but nothing sets it yet. There is no due date.
- **No loan limits.** A borrower can borrow any number of books, including several copies of the same one.
- **Anyone with the permission set** can request or return a loan for any Contact they can see.
