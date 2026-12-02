// Thrown when a user tries to borrow a book that has no available copies.
public class NoAvailableCopiesException extends Exception {
  public static final String MESSAGE = 'No copies of this book are available.';
}
