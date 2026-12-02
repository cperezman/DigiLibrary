@IsTest
private class LibraryBookTriggerHandlerTest {
  private static final String TWO_COPIES = LibraryTestDataFactory.TWO_COPIES_TITLE;
  private static final String ONE_COPY = LibraryTestDataFactory.ONE_COPY_TITLE;
  private static final String NO_COPIES = LibraryTestDataFactory.NO_COPIES_TITLE;
  private static final String ACTIVE = LibraryConstants.STATUS_ACTIVE;
  private static final String RETURNED = LibraryConstants.STATUS_RETURNED;

  @TestSetup
  static void setup() {
    LibraryTestDataFactory.createStandardData();
  }

  // Positive scenarios

  @IsTest
  static void insertingLoanReducesAvailableCopies() {
    Test.startTest();
    LibraryTestDataFactory.createLoan(TWO_COPIES, ACTIVE);
    Test.stopTest();

    Assert.areEqual(1, copies(TWO_COPIES));
  }

  @IsTest
  static void insertingReturnedLoanDoesNotChangeCopies() {
    Test.startTest();
    LibraryTestDataFactory.createLoan(TWO_COPIES, RETURNED);
    Test.stopTest();

    Assert.areEqual(2, copies(TWO_COPIES));
  }

  @IsTest
  static void returningLoanRestoresCopyAndSetsEndDate() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      ACTIVE
    );

    Test.startTest();
    loan.Status__c = RETURNED;
    update loan;
    Test.stopTest();

    Assert.areEqual(1, copies(ONE_COPY));
    Assert.areEqual(
      Date.today(),
      LibraryTestDataFactory.getLoan(loan.Id).Loan_End_Date__c
    );
  }

  @IsTest
  static void returningLoanKeepsEndDateEnteredByUser() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      ACTIVE
    );
    Date enteredDate = Date.today().addDays(-2);

    Test.startTest();
    loan.Status__c = RETURNED;
    loan.Loan_End_Date__c = enteredDate;
    update loan;
    Test.stopTest();

    Assert.areEqual(
      enteredDate,
      LibraryTestDataFactory.getLoan(loan.Id).Loan_End_Date__c
    );
  }

  @IsTest
  static void reopeningLoanTakesCopyAndClearsEndDate() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      RETURNED
    );
    loan.Loan_End_Date__c = Date.today();
    update loan;

    Test.startTest();
    loan.Status__c = ACTIVE;
    update loan;
    Test.stopTest();

    Assert.areEqual(0, copies(ONE_COPY));
    Assert.isNull(LibraryTestDataFactory.getLoan(loan.Id).Loan_End_Date__c);
  }

  @IsTest
  static void changingBookMovesTheCopy() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      TWO_COPIES,
      ACTIVE
    );

    Test.startTest();
    loan.Book__c = LibraryTestDataFactory.getBook(ONE_COPY).Id;
    update loan;
    Test.stopTest();

    Assert.areEqual(2, copies(TWO_COPIES));
    Assert.areEqual(0, copies(ONE_COPY));
  }

  @IsTest
  static void editingOtherFieldsDoesNotChangeCopies() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      TWO_COPIES,
      ACTIVE
    );

    Test.startTest();
    loan.Loan_Start_Date__c = Date.today().addDays(-1);
    update loan;
    Test.stopTest();

    Assert.areEqual(1, copies(TWO_COPIES));
  }

  @IsTest
  static void deletingActiveLoanRestoresCopy() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      ACTIVE
    );

    Test.startTest();
    delete loan;
    Test.stopTest();

    Assert.areEqual(1, copies(ONE_COPY));
  }

  @IsTest
  static void deletingReturnedLoanDoesNotChangeCopies() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      RETURNED
    );

    Test.startTest();
    delete loan;
    Test.stopTest();

    Assert.areEqual(1, copies(ONE_COPY));
  }

  @IsTest
  static void undeletingLoanTakesCopyAgain() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      ACTIVE
    );
    delete loan;

    Test.startTest();
    undelete loan;
    Test.stopTest();

    Assert.areEqual(0, copies(ONE_COPY));
  }

  @IsTest
  static void bulkInsertTakesOneCopyPerLoan() {
    List<Library_Book__c> books = LibraryTestDataFactory.createBooks(200);
    Id borrowerId = LibraryTestDataFactory.getContact(
        LibraryTestDataFactory.BORROWER
      )
      .Id;
    List<Library_Book_Loan__c> loans = new List<Library_Book_Loan__c>();
    for (Library_Book__c book : books) {
      loans.add(LibraryTestDataFactory.buildLoan(book.Id, borrowerId, ACTIVE));
    }

    Test.startTest();
    insert loans;
    Test.stopTest();

    Assert.areEqual(
      200,
      [
        SELECT COUNT()
        FROM Library_Book__c
        WHERE Id IN :books AND Available_Copies__c = 0
      ]
    );
  }

  @IsTest
  static void bypassSkipsCopyChanges() {
    Test.startTest();
    LibraryBookTriggerHandler.bypass = true;
    LibraryTestDataFactory.createLoan(TWO_COPIES, ACTIVE);
    LibraryBookTriggerHandler.bypass = false;
    Test.stopTest();

    Assert.areEqual(2, copies(TWO_COPIES));
  }

  // Negative scenarios

  @IsTest
  static void insertingLoanWithoutCopiesIsBlocked() {
    Test.startTest();
    Database.SaveResult result = Database.insert(newLoan(NO_COPIES), false);
    Test.stopTest();

    Assert.isFalse(result.isSuccess());
    Assert.areEqual(
      NoAvailableCopiesException.MESSAGE,
      result.getErrors()[0].getMessage()
    );
    Assert.areEqual(0, copies(NO_COPIES));
  }

  @IsTest
  static void bulkInsertBlocksOnlyLoansBeyondAvailableCopies() {
    List<Library_Book_Loan__c> loans = new List<Library_Book_Loan__c>{
      newLoan(TWO_COPIES),
      newLoan(TWO_COPIES),
      newLoan(TWO_COPIES)
    };

    Test.startTest();
    List<Database.SaveResult> results = Database.insert(loans, false);
    Test.stopTest();

    Integer saved = 0;
    for (Database.SaveResult result : results) {
      if (result.isSuccess()) {
        saved++;
      }
    }
    Assert.areEqual(2, saved);
    Assert.areEqual(0, copies(TWO_COPIES));
  }

  @IsTest
  static void insertingLoanWithoutBookIsBlocked() {
    Library_Book_Loan__c loan = newLoan(TWO_COPIES);
    loan.Book__c = null;

    Test.startTest();
    Database.SaveResult result = Database.insert(loan, false);
    Test.stopTest();

    Assert.isFalse(result.isSuccess());
  }

  @IsTest
  static void reopeningLoanWithoutCopiesIsBlocked() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      NO_COPIES,
      RETURNED
    );

    Test.startTest();
    loan.Status__c = ACTIVE;
    Database.SaveResult result = Database.update(loan, false);
    Test.stopTest();

    Assert.isFalse(result.isSuccess());
    Assert.areEqual(0, copies(NO_COPIES));
    Assert.areEqual(
      RETURNED,
      LibraryTestDataFactory.getLoan(loan.Id).Status__c
    );
  }

  @IsTest
  static void undeletingLoanWithoutCopiesIsBlocked() {
    Library_Book_Loan__c deletedLoan = LibraryTestDataFactory.createLoan(
      ONE_COPY,
      ACTIVE
    );
    delete deletedLoan;
    LibraryTestDataFactory.createLoan(ONE_COPY, ACTIVE);

    Test.startTest();
    Database.UndeleteResult result = Database.undelete(deletedLoan, false);
    Test.stopTest();

    Assert.isFalse(result.isSuccess());
    Assert.areEqual(0, copies(ONE_COPY));
  }

  // Shortcuts

  // An unsaved active loan for the standard borrower.
  private static Library_Book_Loan__c newLoan(String title) {
    return LibraryTestDataFactory.buildLoan(
      LibraryTestDataFactory.getBook(title).Id,
      LibraryTestDataFactory.getContact(LibraryTestDataFactory.BORROWER).Id,
      ACTIVE
    );
  }

  private static Decimal copies(String title) {
    return LibraryTestDataFactory.getAvailableCopies(title);
  }
}
