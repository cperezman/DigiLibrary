@IsTest
private class LibraryControllerTest {
  @TestSetup
  static void setup() {
    LibraryTestDataFactory.createStandardData();
  }

  // Positive scenarios

  @IsTest
  static void searchBooksReturnsMatchingBooks() {
    Library_Book__c book = oneCopyBook();
    Test.setFixedSearchResults(new List<Id>{ book.Id });

    Test.startTest();
    List<Library_Book__c> books = LibraryController.searchBooks('refactor');
    Test.stopTest();

    Assert.areEqual(1, books.size());
    Assert.areEqual(book.Id, books[0].Id);
  }

  @IsTest
  static void loanBookRegistersLoan() {
    Test.startTest();
    LibraryController.loanBook(oneCopyBook().Id, borrower().Id);
    Test.stopTest();

    Assert.areEqual(1, [SELECT COUNT() FROM Library_Book_Loan__c]);
    Assert.areEqual(0, oneCopyBook().Available_Copies__c);
  }

  @IsTest
  static void getOpenLoansReturnsBorrowersLoans() {
    LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.ONE_COPY_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );

    Test.startTest();
    List<Library_Book_Loan__c> loans = LibraryController.getOpenLoans(
      borrower().Id
    );
    Test.stopTest();

    Assert.areEqual(1, loans.size());
  }

  @IsTest
  static void returnBookMarksLoanReturned() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.ONE_COPY_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );

    Test.startTest();
    LibraryController.returnBook(loan.Id);
    Test.stopTest();

    Assert.areEqual(
      LibraryConstants.STATUS_RETURNED,
      LibraryTestDataFactory.getLoan(loan.Id).Status__c
    );
    Assert.areEqual(1, oneCopyBook().Available_Copies__c);
  }

  // Negative scenarios

  @IsTest
  static void loanBookShowsErrorWhenNoCopiesAreAvailable() {
    Id bookId = LibraryTestDataFactory.getBook(
        LibraryTestDataFactory.NO_COPIES_TITLE
      )
      .Id;

    Test.startTest();
    try {
      LibraryController.loanBook(bookId, borrower().Id);
      Assert.fail('Expected AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.areEqual(NoAvailableCopiesException.MESSAGE, e.getMessage());
    }
    Test.stopTest();

    Assert.areEqual(0, [SELECT COUNT() FROM Library_Book_Loan__c]);
  }

  @IsTest
  static void loanBookShowsErrorWhenBorrowerIsMissing() {
    Test.startTest();
    try {
      LibraryController.loanBook(oneCopyBook().Id, null);
      Assert.fail('Expected AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.areEqual('A book and a borrower are required.', e.getMessage());
    }
    Test.stopTest();
  }

  @IsTest
  static void loanBookShowsErrorWhenSaveFails() {
    // A User Id is not a valid Contact for Borrower__c, so the save fails.
    Test.startTest();
    try {
      LibraryController.loanBook(oneCopyBook().Id, UserInfo.getUserId());
      Assert.fail('Expected AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.isFalse(String.isBlank(e.getMessage()));
    }
    Test.stopTest();

    Assert.areEqual(0, [SELECT COUNT() FROM Library_Book_Loan__c]);
    Assert.areEqual(1, oneCopyBook().Available_Copies__c);
  }

  @IsTest
  static void returnBookShowsErrorWhenLoanIsMissing() {
    Test.startTest();
    try {
      LibraryController.returnBook(null);
      Assert.fail('Expected AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.areEqual('A loan is required.', e.getMessage());
    }
    Test.stopTest();
  }

  @IsTest
  static void returnBookShowsErrorWhenLoanWasDeleted() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.ONE_COPY_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );
    delete loan;

    Test.startTest();
    try {
      LibraryController.returnBook(loan.Id);
      Assert.fail('Expected AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.isFalse(String.isBlank(e.getMessage()));
    }
    Test.stopTest();
  }

  @IsTest
  static void getOpenLoansReturnsNothingForBorrowerWithoutLoans() {
    Test.startTest();
    List<Library_Book_Loan__c> loans = LibraryController.getOpenLoans(
      borrower().Id
    );
    Test.stopTest();

    Assert.areEqual(0, loans.size());
  }

  // Shortcuts

  private static Library_Book__c oneCopyBook() {
    return LibraryTestDataFactory.getBook(
      LibraryTestDataFactory.ONE_COPY_TITLE
    );
  }

  private static Contact borrower() {
    return LibraryTestDataFactory.getContact(LibraryTestDataFactory.BORROWER);
  }
}
