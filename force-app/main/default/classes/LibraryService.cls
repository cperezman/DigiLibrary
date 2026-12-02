// Searches for books, registers loans and returns books.
public with sharing class LibraryService {
  private LibrarySelector selector = new LibrarySelector();

  public List<Library_Book__c> searchBooks(String searchTerm) {
    if (String.isBlank(searchTerm)) {
      return new List<Library_Book__c>();
    }

    // Replace punctuation with spaces, because SOSL reserves many symbols.
    String words = searchTerm.replaceAll('[^\\p{L}\\p{M}\\p{N}]+', ' ').trim();
    if (words.length() < 2) {
      return new List<Library_Book__c>(); // SOSL needs at least 2 characters.
    }

    // "clean co" becomes "clean* co*", which finds "Clean Code".
    return selector.searchBooks(words.replace(' ', '* ') + '*');
  }

  public void loanBook(Id bookId, Id borrowerId) {
    if (bookId == null || borrowerId == null) {
      throw new IllegalArgumentException('A book and a borrower are required.');
    }

    Library_Book__c book = selector.lockBooks(new Set<Id>{ bookId })
      .get(bookId);
    if (book == null) {
      throw new IllegalArgumentException('The book was not found.');
    }
    if (book.Available_Copies__c < 1) {
      throw new NoAvailableCopiesException(NoAvailableCopiesException.MESSAGE);
    }

    // LibraryBookTrigger reduces the available copies.
    insert as user new Library_Book_Loan__c(
      Book__c = bookId,
      Borrower__c = borrowerId,
      Loan_Start_Date__c = Date.today(),
      Status__c = LibraryConstants.STATUS_ACTIVE
    );
  }

  public List<Library_Book_Loan__c> getOpenLoans(Id borrowerId) {
    return selector.getOpenLoans(borrowerId);
  }

  public void returnBook(Id loanId) {
    if (loanId == null) {
      throw new IllegalArgumentException('A loan is required.');
    }

    // LibraryBookTrigger increases the available copies.
    update as user new Library_Book_Loan__c(
      Id = loanId,
      Status__c = LibraryConstants.STATUS_RETURNED
    );
  }
}
