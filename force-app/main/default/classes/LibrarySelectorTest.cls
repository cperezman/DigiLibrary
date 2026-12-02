@IsTest
private class LibrarySelectorTest {
  @TestSetup
  static void setup() {
    LibraryTestDataFactory.createStandardData();
  }

  // Positive scenarios

  @IsTest
  static void searchBooksReturnsBooksSortedByTitle() {
    Map<Id, Library_Book__c> books = allBooks();
    Test.setFixedSearchResults(new List<Id>(books.keySet()));

    Test.startTest();
    List<Library_Book__c> results = new LibrarySelector()
      .searchBooks('martin*');
    Test.stopTest();

    Assert.areEqual(3, results.size());
    Assert.areEqual('Clean Code', results[0].Title__c);
    Assert.areEqual('Dune', results[1].Title__c);
    Assert.areEqual('Refactoring', results[2].Title__c);
    Assert.areEqual('Robert C. Martin', results[0].Author__c);
    Assert.areEqual(2, results[0].Available_Copies__c);
    Assert.areEqual(2, results[0].Total_Copies__c);
  }

  @IsTest
  static void lockBooksReturnsRequestedBooks() {
    Map<Id, Library_Book__c> books = allBooks();

    Test.startTest();
    Map<Id, Library_Book__c> locked = new LibrarySelector()
      .lockBooks(books.keySet());
    Test.stopTest();

    Assert.areEqual(books.keySet(), locked.keySet());
    for (Library_Book__c book : locked.values()) {
      Assert.areEqual(
        books.get(book.Id).Available_Copies__c,
        book.Available_Copies__c
      );
    }
  }

  @IsTest
  static void getOpenLoansReturnsBorrowersOpenLoansWithBookDetails() {
    Library_Book_Loan__c newestLoan = LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      LibraryConstants.STATUS_ACTIVE
    );
    Library_Book_Loan__c olderLoan = LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.ONE_COPY_TITLE,
      LibraryConstants.STATUS_OVERDUE
    );
    olderLoan.Loan_Start_Date__c = Date.today().addDays(-30);
    update olderLoan;

    Test.startTest();
    List<Library_Book_Loan__c> loans = new LibrarySelector()
      .getOpenLoans(borrower().Id);
    Test.stopTest();

    Assert.areEqual(2, loans.size());
    // Newest first.
    Assert.areEqual(newestLoan.Id, loans[0].Id);
    Assert.areEqual(olderLoan.Id, loans[1].Id);
    Assert.areEqual(LibraryConstants.STATUS_OVERDUE, loans[1].Status__c);
    Assert.areEqual(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      loans[0].Book__r.Title__c
    );
    Assert.areEqual('Robert C. Martin', loans[0].Book__r.Author__c);
  }

  // Negative scenarios

  @IsTest
  static void searchBooksReturnsEmptyListWhenNothingMatches() {
    Test.startTest();
    List<Library_Book__c> results = new LibrarySelector()
      .searchBooks('nothing*');
    Test.stopTest();

    Assert.areEqual(0, results.size());
  }

  @IsTest
  static void lockBooksReturnsEmptyMapForUnknownOrNoIds() {
    Library_Book__c deletedBook = LibraryTestDataFactory.buildBook(
      'Deleted Book',
      'Unknown',
      1,
      1
    );
    insert deletedBook;
    delete deletedBook;
    LibrarySelector selector = new LibrarySelector();

    Test.startTest();
    Assert.isTrue(selector.lockBooks(new Set<Id>{ deletedBook.Id }).isEmpty());
    Assert.isTrue(selector.lockBooks(new Set<Id>()).isEmpty());
    Test.stopTest();
  }

  @IsTest
  static void getOpenLoansExcludesReturnedAndOtherBorrowersLoans() {
    LibraryTestDataFactory.createLoan(
      LibraryTestDataFactory.TWO_COPIES_TITLE,
      LibraryConstants.STATUS_RETURNED
    );
    insert LibraryTestDataFactory.buildLoan(
      LibraryTestDataFactory.getBook(LibraryTestDataFactory.TWO_COPIES_TITLE)
        .Id,
      LibraryTestDataFactory.getContact(LibraryTestDataFactory.OTHER_BORROWER)
        .Id,
      LibraryConstants.STATUS_ACTIVE
    );

    Test.startTest();
    List<Library_Book_Loan__c> loans = new LibrarySelector()
      .getOpenLoans(borrower().Id);
    Test.stopTest();

    Assert.areEqual(0, loans.size());
  }

  // Shortcuts

  private static Map<Id, Library_Book__c> allBooks() {
    return new Map<Id, Library_Book__c>(
      [SELECT Id, Available_Copies__c FROM Library_Book__c]
    );
  }

  private static Contact borrower() {
    return LibraryTestDataFactory.getContact(LibraryTestDataFactory.BORROWER);
  }
}
