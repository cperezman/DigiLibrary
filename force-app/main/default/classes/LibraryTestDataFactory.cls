// Creates and finds the test data shared by all library test classes.
@IsTest
public class LibraryTestDataFactory {
  // Standard books, named by how many copies are available.
  public static final String TWO_COPIES_TITLE = 'Clean Code';
  public static final String ONE_COPY_TITLE = 'Refactoring';
  public static final String NO_COPIES_TITLE = 'Dune';

  // Standard borrowers.
  public static final String BORROWER = 'Borrower';
  public static final String OTHER_BORROWER = 'Other Borrower';

  // Users created by createUser.
  public static final String LIBRARY_USER = 'LibraryUser';
  public static final String NO_ACCESS_USER = 'NoAccessUser';

  private static final String EMAIL_DOMAIN = '@digilibrary.test';

  // Creates the three standard books and two borrowers.
  public static void createStandardData() {
    createStandardData(null);
  }

  // Same as createStandardData, with the borrowers owned by contactOwnerId.
  public static void createStandardData(Id contactOwnerId) {
    insert new List<Library_Book__c>{
      buildBook(TWO_COPIES_TITLE, 'Robert C. Martin', 2, 2),
      buildBook(ONE_COPY_TITLE, 'Martin Fowler', 1, 1),
      buildBook(NO_COPIES_TITLE, 'Frank Herbert', 1, 0)
    };

    List<Contact> borrowers = new List<Contact>{
      new Contact(LastName = BORROWER),
      new Contact(LastName = OTHER_BORROWER)
    };
    if (contactOwnerId != null) {
      for (Contact borrower : borrowers) {
        borrower.OwnerId = contactOwnerId;
      }
    }
    insert borrowers;
  }

  // Returns a book without saving it.
  public static Library_Book__c buildBook(
    String title,
    String author,
    Integer totalCopies,
    Integer availableCopies
  ) {
    return new Library_Book__c(
      Title__c = title,
      Author__c = author,
      Total_Copies__c = totalCopies,
      Available_Copies__c = availableCopies
    );
  }

  // Saves the given number of books, each with one available copy.
  public static List<Library_Book__c> createBooks(Integer count) {
    List<Library_Book__c> books = new List<Library_Book__c>();
    for (Integer i = 0; i < count; i++) {
      books.add(buildBook('Bulk Book ' + i, 'Bulk Author', 1, 1));
    }
    insert books;
    return books;
  }

  // Returns a loan without saving it.
  public static Library_Book_Loan__c buildLoan(
    Id bookId,
    Id borrowerId,
    String status
  ) {
    return new Library_Book_Loan__c(
      Book__c = bookId,
      Borrower__c = borrowerId,
      Status__c = status,
      Loan_Start_Date__c = Date.today()
    );
  }

  // Saves and returns a loan for a standard book and borrower.
  public static Library_Book_Loan__c createLoan(
    String bookTitle,
    String status
  ) {
    Library_Book_Loan__c loan = buildLoan(
      getBook(bookTitle).Id,
      getContact(BORROWER).Id,
      status
    );
    insert loan;
    return loan;
  }

  // Creates a Standard User, with or without the Library_Book_Access
  // permission set.
  public static User createUser(String lastName, Boolean withLibraryAccess) {
    User testUser = new User(
      LastName = lastName,
      Alias = lastName.left(8),
      Email = lastName.toLowerCase() + EMAIL_DOMAIN,
      Username = lastName.toLowerCase() +
        '.' +
        UserInfo.getOrganizationId() +
        EMAIL_DOMAIN,
      ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User']
      .Id,
      TimeZoneSidKey = 'America/New_York',
      LocaleSidKey = 'en_US',
      LanguageLocaleKey = 'en_US',
      EmailEncodingKey = 'UTF-8'
    );

    // Running as the current user avoids mixed DML errors with other data.
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert testUser;
      if (withLibraryAccess) {
        insert new PermissionSetAssignment(
          AssigneeId = testUser.Id,
          PermissionSetId = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Library_Book_Access'
          ]
          .Id
        );
      }
    }
    return testUser;
  }

  public static User getUser(String lastName) {
    String email = lastName.toLowerCase() + EMAIL_DOMAIN;
    return [SELECT Id FROM User WHERE Email = :email LIMIT 1];
  }

  public static Library_Book__c getBook(String title) {
    return [
      SELECT Id, Title__c, Author__c, Total_Copies__c, Available_Copies__c
      FROM Library_Book__c
      WHERE Title__c = :title
    ];
  }

  public static Decimal getAvailableCopies(String title) {
    return getBook(title).Available_Copies__c;
  }

  public static Contact getContact(String lastName) {
    return [SELECT Id FROM Contact WHERE LastName = :lastName];
  }

  public static Library_Book_Loan__c getLoan(Id loanId) {
    return [
      SELECT
        Id,
        Book__c,
        Borrower__c,
        Status__c,
        Loan_Start_Date__c,
        Loan_End_Date__c
      FROM Library_Book_Loan__c
      WHERE Id = :loanId
    ];
  }
}
