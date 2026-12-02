@IsTest
private class LibraryServiceTest {
  @TestSetup
  static void setup() {
    User libraryUser = LibraryTestDataFactory.createUser(
      LibraryTestDataFactory.LIBRARY_USER,
      true
    );
    LibraryTestDataFactory.createUser(
      LibraryTestDataFactory.NO_ACCESS_USER,
      false
    );
    // The library user owns the borrowers, so they can see them.
    LibraryTestDataFactory.createStandardData(libraryUser.Id);
  }

  // Positive scenarios

  @IsTest
  static void searchBooksReturnsMatchingBooks() {
    Library_Book__c book = LibraryTestDataFactory.getBook(
      LibraryTestDataFactory.TWO_COPIES_TITLE
    );
    Test.setFixedSearchResults(new List<Id>{ book.Id });

    List<Library_Book__c> books;
    System.runAs(libraryUser()) {
      Test.startTest();
      books = new LibraryService().searchBooks('clean co');
      Test.stopTest();
    }

    Assert.areEqual(1, books.size());
    Assert.areEqual(LibraryTestDataFactory.TWO_COPIES_TITLE, books[0].Title__c);
  }

  @IsTest
  static void loanBookCreatesLoanAndReducesCopies() {
    Library_Book__c book = LibraryTestDataFactory.getBook(
      LibraryTestDataFactory.TWO_COPIES_TITLE
    );
    Contact borrower = borrower();

    System.runAs(libraryUser()) {
      Test.startTest();
      new LibraryService().loanBook(book.Id, borrower.Id);
      Test.stopTest();
    }

    Library_Book_Loan__c loan = LibraryTestDataFactory.getLoan(
      [SELECT Id FROM Library_Book_Loan__c].Id
    );
    Assert.areEqual(book.Id, loan.Book__c);
    Assert.areEqual(borrower.Id, loan.Borrower__c);
    Assert.areEqual(LibraryConstants.STATUS_ACTIVE, loan.Status__c);
    Assert.areEqual(Date.today(), loan.Loan_Start_Date__c);
    Assert.areEqual(
      1,
      LibraryTestDataFactory.getAvailableCopies(
        LibraryTestDataFactory.TWO_COPIES_TITLE
      )
    );
  }

  @IsTest
  static void getOpenLoansReturnsOnlyOpenLoans() {
    LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );
    LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      LibraryConstants.STATUS_RETURNED
    );

    List<Library_Book_Loan__c> loans;
    System.runAs(libraryUser()) {
      Test.startTest();
      loans = new LibraryService().getOpenLoans(borrower().Id);
      Test.stopTest();
    }

    Assert.areEqual(1, loans.size());
    Assert.areEqual(LibraryConstants.STATUS_ACTIVE, loans[0].Status__c);
  }

  @IsTest
  static void returnBookMarksLoanReturnedAndRestoresCopy() {
    Library_Book_Loan__c loan = LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );

    System.runAs(libraryUser()) {
      Test.startTest();
      new LibraryService().returnBook(loan.Id);
      Test.stopTest();
    }

    loan = LibraryTestDataFactory.getLoan(loan.Id);
    Assert.areEqual(LibraryConstants.STATUS_RETURNED, loan.Status__c);
    Assert.areEqual(Date.today(), loan.Loan_End_Date__c);
    Assert.areEqual(
      2,
      LibraryTestDataFactory.getAvailableCopies(
        LibraryTestDataFactory.TWO_COPIES_TITLE
      )
    );
  }

  // Negative scenarios

  @IsTest
  static void searchBooksReturnsNothingForBlankOrShortTerms() {
    LibraryService service = new LibraryService();

    Test.startTest();
    Assert.areEqual(0, service.searchBooks(null).size());
    Assert.areEqual(0, service.searchBooks('   ').size());
    Assert.areEqual(0, service.searchBooks('a').size());
    Assert.areEqual(0, service.searchBooks('!?').size());
    Test.stopTest();
  }

  @IsTest
  static void loanBookThrowsWhenNoCopiesAreAvailable() {
    Library_Book__c book = LibraryTestDataFactory.getBook(
      LibraryTestDataFactory.NO_COPIES_TITLE
    );
    Contact borrower = borrower();

    System.runAs(libraryUser()) {
      Test.startTest();
      try {
        new LibraryService().loanBook(book.Id, borrower.Id);
        Assert.fail('Expected NoAvailableCopiesException');
      } catch (NoAvailableCopiesException e) {
        Assert.areEqual(NoAvailableCopiesException.MESSAGE, e.getMessage());
      }
      Test.stopTest();
    }

    Assert.areEqual(0, [SELECT COUNT() FROM Library_Book_Loan__c]);
  }

  @IsTest
  static void loanBookThrowsWhenBookOrBorrowerIsMissing() {
    Id bookId = LibraryTestDataFactory.getBook(
        LibraryTestDataFactory.TWO_COPIES_TITLE
      )
      .Id;
    Id borrowerId = borrower().Id;
    LibraryService service = new LibraryService();

    Test.startTest();
    try {
      service.loanBook(null, borrowerId);
      Assert.fail('Expected IllegalArgumentException for a missing book');
    } catch (IllegalArgumentException e) {
      Assert.areEqual('A book and a borrower are required.', e.getMessage());
    }
    try {
      service.loanBook(bookId, null);
      Assert.fail('Expected IllegalArgumentException for a missing borrower');
    } catch (IllegalArgumentException e) {
      Assert.areEqual('A book and a borrower are required.', e.getMessage());
    }
    Test.stopTest();
  }

  @IsTest
  static void loanBookThrowsWhenBookDoesNotExist() {
    Library_Book__c book = LibraryTestDataFactory.buildBook(
      'Deleted Book',
      'Unknown',
      1,
      1
    );
    insert book;
    delete book;

    Test.startTest();
    try {
      new LibraryService().loanBook(book.Id, borrower().Id);
      Assert.fail('Expected IllegalArgumentException');
    } catch (IllegalArgumentException e) {
      Assert.areEqual('The book was not found.', e.getMessage());
    }
    Test.stopTest();
  }

  @IsTest
  static void loanBookFailsForUserWithoutLibraryAccess() {
    Library_Book__c book = LibraryTestDataFactory.getBook(
      LibraryTestDataFactory.TWO_COPIES_TITLE
    );
    Contact borrower = borrower();

    System.runAs(LibraryTestDataFactory.getUser(
      LibraryTestDataFactory.NO_ACCESS_USER
    )) {
      Test.startTest();
      try {
        new LibraryService().loanBook(book.Id, borrower.Id);
        Assert.fail('Expected an access error');
      } catch (Exception e) {
        Assert.isNotNull(e.getMessage());
      }
      Test.stopTest();
    }

    Assert.areEqual(0, [SELECT COUNT() FROM Library_Book_Loan__c]);
    Assert.areEqual(
      2,
      LibraryTestDataFactory.getAvailableCopies(
        LibraryTestDataFactory.TWO_COPIES_TITLE
      )
    );
  }

  @IsTest
  static void returnBookThrowsWhenLoanIsMissing() {
    Test.startTest();
    try {
      new LibraryService().returnBook(null);
      Assert.fail('Expected IllegalArgumentException');
    } catch (IllegalArgumentException e) {
      Assert.areEqual('A loan is required.', e.getMessage());
    }
    Test.stopTest();
  }

  // Shortcuts

  private static User libraryUser() {
    return LibraryTestDataFactory.getUser(LibraryTestDataFactory.LIBRARY_USER);
  }

  private static Contact borrower() {
    return LibraryTestDataFactory.getContact(LibraryTestDataFactory.BORROWER);
  }
}
