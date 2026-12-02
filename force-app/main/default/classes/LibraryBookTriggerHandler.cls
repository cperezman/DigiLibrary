/**
 * Keeps Available_Copies__c correct. A loan holds one copy until it is Returned. 
 */
public without sharing class LibraryBookTriggerHandler {
  // Set to true to skip this handler, for example during a data import.
  public static Boolean bypass = false;

  private LibrarySelector selector = new LibrarySelector();

  /**
   * Single entry point: sends each trigger event to its method.
   */
  public void run() {
    if (bypass) {
      return;
    }

    List<Library_Book_Loan__c> newLoans = (List<Library_Book_Loan__c>) Trigger.new;
    List<Library_Book_Loan__c> oldLoans = (List<Library_Book_Loan__c>) Trigger.old;
    Map<Id, Library_Book_Loan__c> oldLoanMap = (Map<Id, Library_Book_Loan__c>) Trigger.oldMap;

    switch on Trigger.operationType {
      when BEFORE_UPDATE {
        setEndDates(newLoans, oldLoanMap);
      }
      when AFTER_INSERT, AFTER_UNDELETE {
        takeCopies(newLoans);
      }
      when AFTER_UPDATE {
        updateCopies(newLoans, oldLoanMap);
      }
      when AFTER_DELETE {
        giveBackCopies(oldLoans);
      }
    }
  }

  // The end date is the day the book is returned.
  private void setEndDates(
    List<Library_Book_Loan__c> loans,
    Map<Id, Library_Book_Loan__c> oldLoans
  ) {
    for (Library_Book_Loan__c loan : loans) {
      Boolean wasReturned = isReturned(oldLoans.get(loan.Id));
      Boolean isReturnedNow = isReturned(loan);

      if (isReturnedNow && !wasReturned && loan.Loan_End_Date__c == null) {
        loan.Loan_End_Date__c = Date.today();
      } else if (wasReturned && !isReturnedNow) {
        loan.Loan_End_Date__c = null; // The loan was reopened.
      }
    }
  }

  // Gives back the old copy, then takes one for the new values. Skips loans
  // whose status and book did not change.
  private void updateCopies(
    List<Library_Book_Loan__c> loans,
    Map<Id, Library_Book_Loan__c> oldLoans
  ) {
    List<Library_Book_Loan__c> changedLoans = new List<Library_Book_Loan__c>();
    List<Library_Book_Loan__c> previousLoans = new List<Library_Book_Loan__c>();

    for (Library_Book_Loan__c loan : loans) {
      Library_Book_Loan__c oldLoan = oldLoans.get(loan.Id);
      if (
        loan.Status__c != oldLoan.Status__c ||
        loan.Book__c != oldLoan.Book__c
      ) {
        changedLoans.add(loan);
        previousLoans.add(oldLoan);
      }
    }

    if (!changedLoans.isEmpty()) {
      giveBackCopies(previousLoans);
      takeCopies(changedLoans);
    }
  }

  private void takeCopies(List<Library_Book_Loan__c> loans) {
    Map<Id, Library_Book__c> books = getBooks(loans);

    for (Library_Book_Loan__c loan : loans) {
      if (isReturned(loan)) {
        continue;
      }
      Library_Book__c book = books.get(loan.Book__c);
      if (book == null || book.Available_Copies__c < 1) {
        loan.addError(NoAvailableCopiesException.MESSAGE);
      } else {
        book.Available_Copies__c -= 1;
      }
    }

    update as system books.values();
  }

  private void giveBackCopies(List<Library_Book_Loan__c> loans) {
    Map<Id, Library_Book__c> books = getBooks(loans);

    for (Library_Book_Loan__c loan : loans) {
      if (!isReturned(loan)) {
        books.get(loan.Book__c).Available_Copies__c += 1;
      }
    }

    update as system books.values();
  }

  private Map<Id, Library_Book__c> getBooks(List<Library_Book_Loan__c> loans) {
    Set<Id> bookIds = new Set<Id>();
    for (Library_Book_Loan__c loan : loans) {
      bookIds.add(loan.Book__c);
    }
    return selector.lockBooks(bookIds);
  }

  // A returned loan no longer holds a copy of the book.
  private static Boolean isReturned(Library_Book_Loan__c loan) {
    return loan.Status__c == LibraryConstants.STATUS_RETURNED;
  }
}
