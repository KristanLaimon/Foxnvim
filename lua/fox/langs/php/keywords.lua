local M = {}

-- Original examples and notes based on https://www.php.net/manual/en/reserved.keywords.php.
local docs = {
	abstract = [=[
Declares a class that cannot be instantiated, or a member that concrete subclasses must implement.

```php
abstract class Exporter { abstract public function export(array $rows): string; }
```

An abstract class can still have a constructor, state, and concrete methods. Abstract methods end with a semicolon. PHP 8.4 additionally supports abstract properties with required get or set operations.
]=],
	["and"] = [=[
Logical AND. PHP skips the right operand when the left operand is falsey.

```php
$allowed = true and false; // $allowed is true
$allowed = true && false;  // $allowed is false
```

Assignment binds more tightly than `and`. Add parentheses around the logical expression to assign its result.
]=],
	array = [=[
An ordered map with integer or string keys. Use `array(...)` or `[...]` to construct one, and `array` as a type declaration.

```php
$ports = ['http' => 80, 'https' => 443];
$ports['ssh'] = 22;
```

Decimal integer string keys such as `'80'` become integers. Repeating a key replaces its value. Short syntax arrived in PHP 5.4. Array spread arrived in 7.4 and gained string-key support in 8.1. PHP 8.5 deprecates null keys.
]=],
	as = [=[
Binds loop variables in `foreach`, aliases an import, or adapts a trait method.

```php
use Vendor\Cache\Client as CacheClient;
foreach ($ports as $service => $port) {
    echo "$service=$port\n";
}
```

In a trait adaptation, `log as private writeLog;` adds a private alias and keeps the original method. PHP 8.3 added `as final` for imported trait methods.
]=],
	["break"] = [=[
Exits the current loop or switch. A positive integer can target an enclosing level.

```php
foreach ($groups as $group) {
    foreach ($group as $item) {
        if ($item === $needle) { break 2; }
    }
}
```

A switch counts as one level. Use `return` to exit the enclosing function with a value.
]=],
	callable = [=[
Accepts a value PHP can invoke, such as a closure, a function name, or an accessible object-method pair.

```php
function transform(array $items, callable $operation): array {
    return array_map($operation, $items);
}
$lower = transform(['PHP'], strtolower(...)); // PHP 8.1+
```

The type cannot express a signature. Use `Closure` for a typed property. PHP 8.2 deprecated context-dependent callables such as `'self::handle'`.
]=],
	case = [=[
Defines a switch branch or an enum member.

```php
switch ($command) {
    case 'start':
    case 'resume':
        start_worker();
        break;
}
```

Adjacent labels can share a body. A branch without an exit falls through. PHP 8.1 added enum cases. PHP 8.5 deprecates ending a switch label with a semicolon.
]=],
	catch = [=[
Handles the first matching Throwable raised while a try block is active.

```php
try {
    return json_decode($input, true, flags: JSON_THROW_ON_ERROR);
} catch (\JsonException $error) {
    return ['error' => $error->getMessage()];
}
```

Put more specific types first. Exception and Error both implement Throwable. PHP 7.1 added multi-catch with a vertical bar, and PHP 8.0 made the caught variable optional.
]=],
	class = [=[
Declares a class. The separate `Type::class` syntax gives its resolved class name as a string.

```php
use App\Service\Mailer;
class ReceiptSender {
    public function __construct(private Mailer $mailer) {}
}
echo Mailer::class; // App\Service\Mailer
```

The class-name expression resolves imports without checking that the class exists. PHP 7.0 added anonymous classes. PHP 8.0 added constructor promotion and `$object::class`.
]=],
	clone = [=[
Makes a shallow copy of an object, then calls the copy's `__clone()` method if defined.

```php
$draft = clone $published;
$draft->title = 'Working copy';
```

Nested objects remain shared unless explicitly cloned. PHP 8.3 lets `__clone()` reinitialize readonly properties. PHP 8.5 added `clone($object, ['title' => 'Working copy'])` to apply property overrides after the hook, subject to visibility.
]=],
	const = [=[
Declares a namespace constant or a constant on a class, interface, trait, or enum.

```php
const DEFAULT_PORT = 8080;
class Server {
    public const int DEFAULT_TIMEOUT = 30; // PHP 8.3+
}
```

Use `define()` for a runtime value or conditional global definition. Class constant visibility arrived in PHP 7.1, final constants in 8.1, trait constants in 8.2, and typed class constants in 8.3.
]=],
	continue = [=[
Skips to the next loop iteration. An optional positive level targets an enclosing loop.

```php
foreach ($paths as $path) {
    if (!is_file($path)) { continue; }
    process_file($path);
}
```

A nested switch counts as one level. Plain continue inside a switch acts like break and warns since PHP 7.3. Use `continue 2` there to advance the enclosing loop.
]=],
	declare = [=[
Sets a directive for a PHP file or block, such as strict scalar typing or tick callbacks.

```php
<?php
declare(strict_types=1);
function double(int $value): int { return $value * 2; }
```

Strict typing arrived in PHP 7.0 and its declaration must be the first statement. The caller's file controls the strictness of scalar arguments. An integer is still accepted for a float declaration.
]=],
	default = [=[
Defines the fallback branch of a switch or match.

```php
$label = match ($status) {
    200 => 'OK',
    default => 'Unknown status',
};
```

Without a fallback, an unmatched switch can do nothing, while an unmatched match throws UnhandledMatchError.
]=],
	die = [=[
Alias of exit. It ends the script, including from a function or an included file.

```php
fwrite(STDERR, "Configuration missing\n");
die(1); // Nonzero CLI status
```

A string argument prints a message and exits with status 0. PHP 8.4 treats die as a function with normal argument typing and retains the bare statement form.
]=],
	["do"] = [=[
Runs a loop body before checking its condition. The first iteration always starts.

```php
do {
    $response = fetch_page($next);
    $next = $response['next'];
} while ($next !== null);
```

The closing condition needs a semicolon. A continue in the body proceeds to the condition.
]=],
	echo = [=[
Writes one or more expressions to output.

```php
echo 'Hello, ', htmlspecialchars($name, ENT_QUOTES, 'UTF-8'), '!';
```

Echo has no return value and adds neither a newline nor escaping. The short output tag `<?= ... ?>` has been independent of `short_open_tag` since PHP 5.4.
]=],
	["else"] = [=[
Runs when all earlier conditions in an if chain are falsey.

```php
if ($stock > 0) {
    show_buy_button();
} else {
    show_out_of_stock();
}
```

With unbraced nested conditions, else binds to the nearest unmatched if. Braces make the association explicit.
]=],
	["elseif"] = [=[
Tests another condition after the earlier branches fail. The first truthy branch runs.

```php
if ($age < 13) {
    $group = 'child';
} elseif ($age < 18) {
    $group = 'teen';
} else {
    $group = 'adult';
}
```

Brace syntax also accepts `else if`. Inside `if (...): ... endif;`, write elseif as one word.
]=],
	empty = [=[
Returns true for unset values or values that convert to false, without warning for an undefined variable or key.

```php
empty($settings['theme']); // true if the key is absent
empty('0');                // true
empty('false');            // false
```

Use isset to accept falsey values other than null, or array_key_exists if an existing null counts as present. PHP 5.5 allowed expressions in empty.
]=],
	enddeclare = [=[
Closes a colon-style declare block.

```php
declare(ticks=1):
    run_work();
enddeclare;
```

The directive applies to the enclosed block. A file-level `declare(strict_types=1);` uses no closing keyword.
]=],
	endfor = [=[
Closes a colon-style for loop, commonly used in a template.

```php
<?php for ($i = 1; $i <= 3; $i++): ?>
    <li>Item <?= $i ?></li>
<?php endfor; ?>
```

The opening clause takes a colon and the closing keyword takes a semicolon. Use matching braces when choosing brace syntax.
]=],
	endforeach = [=[
Closes a colon-style foreach block.

```php
<?php foreach ($names as $name): ?>
    <li><?= htmlspecialchars($name, ENT_QUOTES, 'UTF-8') ?></li>
<?php endforeach; ?>
```

An empty iterable renders no rows. The loop's variables remain in scope when it finishes.
]=],
	endif = [=[
Closes a colon-style if chain.

```php
<?php if ($signedIn): ?>
    <a href="/account">Account</a>
<?php else: ?>
    <a href="/login">Sign in</a>
<?php endif; ?>
```

Use colons on the opening branches and a semicolon after endif. Keep the whole chain in the same syntax.
]=],
	endswitch = [=[
Closes a colon-style switch block.

```php
<?php switch ($state):
case 'ready': ?>
    Ready
    <?php break; ?>
<?php default: ?>
    Waiting
<?php endswitch; ?>
```

Keep switch and its first case in the same PHP block so there is no inline output before the first label. Fallthrough still applies.
]=],
	endwhile = [=[
Closes a colon-style while loop.

```php
<?php while (($row = $statement->fetch()) !== false): ?>
    <p><?= htmlspecialchars($row['name'], ENT_QUOTES, 'UTF-8') ?></p>
<?php endwhile; ?>
```

The loop can run zero times. A do-while loop closes with its condition and semicolon.
]=],
	enum = [=[
Declares a type with a fixed set of cases. Available from PHP 8.1.

```php
enum Status: string {
    case Draft = 'draft';
    case Published = 'published';
}
$status = Status::tryFrom('draft'); // Status::Draft
```

Cases are singleton objects. Backed cases have unique string or integer values. Only backed enums have from and tryFrom. An unknown value throws in from and returns null in tryFrom.
]=],
	eval = [=[
Compiles and runs PHP source in a string, using the caller's variable scope.

```php
$subtotal = 10;
$result = eval('return $subtotal * 2;'); // 20
```

Use trusted source only. Decode configuration as data. Without return, eval yields null. Invalid PHP code throws ParseError from PHP 7.0.
]=],
	exit = [=[
Terminates the script with an optional status code or message.

```php
if (!$configured) {
    fwrite(STDERR, "Configuration missing\n");
    exit(1);
}
```

An integer sets the process status. A string prints a message and exits with status 0. Shutdown callbacks and destructors run, but finally blocks are skipped. PHP 8.4 added named arguments and normal type checking.
]=],
	extends = [=[
Inherits members from a parent class or combines parent interface contracts.

```php
interface Cache extends Readable, Writable {}
class DiskCache extends BaseCache implements Cache {}
```

Classes have at most one parent. A child constructor must call the parent constructor explicitly if it needs parent initialization. PHP 7.4 completed support for covariant returns and contravariant parameters.
]=],
	final = [=[
Prevents extension of a class or overriding of an inherited member.

```php
final class RequestId {
    public function __construct(public string $value) {}
}
```

A final class can still contain mutable state. Final constants arrived in PHP 8.1, final properties in 8.4, and final promoted properties in 8.5.
]=],
	finally = [=[
Runs when control leaves try or catch, including when an exception propagates or a return is pending.

```php
$stream = fopen($path, 'rb');
if ($stream === false) { throw new \RuntimeException('Cannot open file'); }
try {
    return stream_get_contents($stream);
} finally {
    fclose($stream);
}
```

Available since PHP 5.5. A return or throw in finally can replace a pending result. Exit skips the block.
]=],
	fn = [=[
Declares a single-expression arrow function that captures referenced outer variables by value.

```php
$rate = 2;
$double = fn (int $value): int => $value * $rate;
$rate = 3;
echo $double(4); // 8
```

Added in PHP 7.4. Use a traditional closure with `use (&$name)` to update an outer variable. A non-static arrow function declared in object scope can access $this.
]=],
	["for"] = [=[
Runs initialization once, tests a condition before each iteration, and evaluates the update afterward.

```php
for ($i = 0, $count = count($items); $i < $count; $i++) {
    echo $items[$i];
}
```

Each section can contain comma-separated expressions. Only the final condition expression decides whether to continue. An empty condition means true.
]=],
	foreach = [=[
Iterates over an array or Traversable, binding values and optionally keys. Ordinary objects can also expose their visible properties.

```php
foreach ($prices as $key => &$price) {
    $price *= 1.10;
}
unset($price);
```

A by-reference loop leaves its value variable bound to the last element. Unset it before reusing the name. In PHP 7.0 and later, by-value array iteration continues over the original values even if the array changes during the loop.
]=],
	["function"] = [=[
Declares a named function, method, or anonymous closure.

```php
$prefix = 'app:';
$makeKey = function (string $name) use ($prefix): string {
    return $prefix . $name;
};
```

Conditional function declarations exist only once execution reaches them. Closures can explicitly capture outer locals with use. PHP 7.0 added scalar parameter and return types, while PHP 8.0 added named arguments.
]=],
	global = [=[
Binds a local name to the matching variable in global scope.

```php
$total = 0;
function register_sale(int $amount): void {
    global $total;
    $total += $amount;
}
```

The binding is a reference, so updating the local updates the global. Superglobals such as $_SERVER are already available in functions.
]=],
	["goto"] = [=[
Jumps to a case-sensitive label in the same file and execution context.

```php
if (!$configured) { goto done; }
run_work();
done:
echo "Finished\n";
```

Available since PHP 5.3. A jump can leave a loop or switch, but cannot enter one or cross a function boundary.
]=],
	["if"] = [=[
Runs a block when its condition converts to true.

```php
if (($position = strpos($name, ':')) !== false) {
    echo substr($name, 0, $position);
}
```

A successful search at offset 0 would fail a truthiness check. Compare the failure sentinel explicitly. Templates may use `if (...): ... endif;`.
]=],
	implements = [=[
Declares the interfaces a class or enum satisfies.

```php
class Collection implements \Countable {
    public function __construct(private array $items) {}
    public function count(): int { return count($this->items); }
}
```

Separate interface names with commas. Implementing methods must be public and signature-compatible. PHP 8.4 interfaces can also require public property read or write access.
]=],
	include = [=[
Executes a PHP file in the current variable scope. Its return expression becomes the include's value.

```php
$labels = include __DIR__ . '/labels.php';
if ($labels === false) { $labels = []; }
```

A missing file warns and returns false. A successful file without return yields 1. __DIR__ anchors the path to the current source file. Use a trusted path.
]=],
	include_once = [=[
Includes a file only on its first inclusion in the current script execution.

```php
include_once __DIR__ . '/optional_helpers.php';
```

The first successful include can return a value from the file. Later calls for that file return true. A missing file warns and returns false.
]=],
	instanceof = [=[
Checks whether an object is an instance of a class, a subclass, or an implementation of an interface.

```php
if ($error instanceof \JsonException) {
    echo $error->getMessage();
}
```

Scalar values return false. PHP 8.0 lets a parenthesized expression supply the class name, as in `$object instanceof ($types[$kind])`.
]=],
	insteadof = [=[
Selects the winning implementation when two imported traits provide the same method.

```php
class Exporter {
    use JsonWriter, CsvWriter {
        JsonWriter::write insteadof CsvWriter;
        CsvWriter::write as writeCsv;
    }
}
```

List the losing trait after insteadof. Add an alias with as to call the discarded implementation too. Trait adaptations are available from PHP 5.4.
]=],
	interface = [=[
Defines a contract that classes or enums can implement.

```php
interface Clock {
    public function now(): \DateTimeImmutable;
}
```

An interface can extend multiple interfaces. Its methods are public and have no bodies. PHP 8.4 introduced property contracts such as `public string $name { get; }`.
]=],
	isset = [=[
Returns true when every specified variable or offset is defined and non-null.

```php
$options = ['retry' => 0, 'timeout' => null];
isset($options['retry']); // true
isset($options['retry'], $options['timeout']); // false
```

The checks stop at the first missing or null operand. Use array_key_exists to detect a key containing null. Inaccessible object properties can trigger __isset().
]=],
	list = [=[
Destructures an array into variables. Use explicit keys for an associative array.

```php
['id' => $id, 'name' => $name] = $row;
list($first, , $third) = ['a', 'b', 'c'];
```

PHP 7.1 added keyed destructuring and the short [] form. PHP 7.3 added references. A missing key produces null and a diagnostic. PHP 8.5 warns when destructuring a non-array value other than null.
]=],
	match = [=[
Yields the result of the arm selected by strict comparison. Available from PHP 8.0.

```php
$message = match ($status) {
    200, 204 => 'Success',
    404 => 'Missing',
    default => throw new \UnexpectedValueException('Unknown status'),
};
```

Only one result expression runs and arms never fall through. An unmatched value throws UnhandledMatchError. `match (true)` can test Boolean conditions in order.
]=],
	namespace = [=[
Groups class, function, and constant names. The namespace prefix explicitly addresses the current namespace.

```php
<?php
namespace App\Billing;
function tax(int $subtotal): int { return intdiv($subtotal, 10); }
echo namespace\tax(100);
```

Available from PHP 5.3. The declaration goes before other statements except declare. Unqualified class names resolve in the current namespace unless imported. Unqualified functions and constants can fall back to global scope.
]=],
	new = [=[
Instantiates a class and runs its constructor.

```php
$zone = new \DateTimeZone('UTC');
$timestamp = new \DateTimeImmutable('now', $zone);
```

Dynamic class-name strings need the resolved name. PHP 7.0 added anonymous classes. PHP 8.1 allows new in selected initializers such as parameter defaults. PHP 8.4 supports `new Widget()->render()` without parentheses around the instantiation.
]=],
	["or"] = [=[
Logical OR. PHP skips the right operand when the left operand is truthy.

```php
$enabled = false or true; // $enabled is false
$enabled = false || true; // $enabled is true
```

Assignment binds more tightly than or. Both operators yield Booleans. Use the null coalescing operator to pick a value based on whether it is set and non-null.
]=],
	print = [=[
Outputs one expression and returns the integer 1.

```php
print "Saved\n";
```

The result is constant even for an empty string. Use echo for comma-separated output expressions. Print adds neither a newline nor escaping.
]=],
	private = [=[
Restricts access to a member to the declaring class.

```php
class Credentials {
    public function __construct(private string $token) {}
}
```

Other instances of the same class can access its private members from class scope. PHP 7.1 added private class constants. PHP 8.4 lets `private(set)` restrict writes to an otherwise readable property and makes that property final.
]=],
	protected = [=[
Makes a member accessible within its class and related classes in the inheritance hierarchy.

```php
abstract class Job {
    protected function label(): string { return static::class; }
}
```

External callers cannot read protected members directly. PHP 7.1 added protected class constants. PHP 8.4 added `protected(set)` for properties with broader read access.
]=],
	public = [=[
Makes a class member accessible from any scope.

```php
class Counter {
    public private(set) int $count = 0; // PHP 8.4+
    public function increment(): void { $this->count++; }
}
```

Methods and class constants are public by default. PHP 8.4 lets you keep a property publicly readable while limiting who can write it.
]=],
	readonly = [=[
Restricts property reassignment, or applies that restriction to every instance property of a readonly class.

```php
readonly class Receipt {
    public function __construct(public string $number) {}
}
```

Typed readonly properties arrived in PHP 8.1 and readonly classes in 8.2. The modifier does not freeze the internals of objects stored in a property. PHP 8.3 permits reinitialization in __clone(). PHP 8.4 gives readonly properties implicit protected(set) visibility instead of private(set).
]=],
	require = [=[
Executes a mandatory PHP file, yielding any value returned by the file.

```php
$config = require __DIR__ . '/config.php';
```

Failure terminates execution unless the Error is caught in PHP 8.0 and later. Earlier versions issued an E_COMPILE_ERROR. Use a trusted path rooted at __DIR__ when loading local files.
]=],
	require_once = [=[
Executes a mandatory PHP file at most once per script execution.

```php
require_once __DIR__ . '/bootstrap.php';
```

Later calls for a loaded file return true rather than the first result. Use ordinary require when you need a file that returns data to run each time.
]=],
	["return"] = [=[
Leaves the current function or included file and passes an optional result to its caller.

```php
function positive(int $value): bool {
    if ($value <= 0) { return false; }
    return true;
}
```

With no expression, an untyped function returns null. A void function permits only a bare return. PHP 7.0 added generator return values, which callers can retrieve with Generator::getReturn() after completion.
]=],
	static = [=[
Declares class-level members or persistent local variables. In class scope, static can also refer to the class used for the call.

```php
class BaseRecord {
    public static function create(): static { return new static(); }
}
```

The return type static arrived in PHP 8.0. A static method has no $this. A local static variable retains its value between calls. PHP 8.3 allows local static initializers to use arbitrary expressions, evaluated when the variable initializes.
]=],
	switch = [=[
Compares one value with case expressions using loose equality.

```php
switch ($mode) {
    case 'preview':
        show_preview();
        break;
    default:
        show_summary();
}
```

After a case matches, execution falls through until it encounters an exit or reaches the end. PHP 8.0 changed loose number-to-string comparisons and introduced strict match expressions.
]=],
	throw = [=[
Raises a Throwable, transferring control to a matching handler or propagating up the call stack.

```php
$identifier = $input['id'] ?? throw new \InvalidArgumentException('Missing id');
```

PHP 7.0 introduced Throwable for both Exception and Error. PHP 8.0 made throw an expression so it can be used in null coalescing, match arms, and arrow functions.
]=],
	trait = [=[
Declares reusable methods and members that classes import with use.

```php
trait HasSlug {
    public function slug(string $title): string {
        return strtolower(str_replace(' ', '-', $title));
    }
}
class Article { use HasSlug; }
```

Traits arrived in PHP 5.4 and cannot be instantiated. A class method wins over a trait method, which wins over an inherited method. PHP 8.2 added trait constants. PHP 8.3 gives a child a separate static property when it explicitly reuses its parent's trait.
]=],
	try = [=[
Starts a block whose failures can be handled by catch and whose cleanup can be defined by finally.

```php
try {
    $message = json_decode($json, true, flags: JSON_THROW_ON_ERROR);
} catch (\JsonException $error) {
    $message = [];
}
```

A try needs at least one catch or finally. PHP 5.5 introduced finally-only blocks. Ordinary PHP warnings are not thrown exceptions unless code converts them.
]=],
	unset = [=[
Removes a variable binding or array element, or unsets an accessible property.

```php
$items = ['a', 'b', 'c'];
unset($items[1]); // Keys 0 and 2 remain
$items = array_values($items);
```

Unsetting an array key leaves the others unchanged. An object can stay alive through another reference. PHP 8.0 removed the unrelated `(unset)` cast.
]=],
	use = [=[
Imports a namespace name, applies a trait, or captures outer variables in a traditional closure.

```php
use App\Http\Response;
$prefix = 'job:';
$makeId = function (int $id) use ($prefix): string {
    return $prefix . $id;
};
```

Imports are file-level aliases and do not load files. PHP 5.6 added function and constant imports. A closure captures by value unless its use clause includes an ampersand.
]=],
	var = [=[
Legacy spelling for a public property declaration.

```php
class LegacyOptions { var $enabled = true; }
class Options { public $enabled = true; }
```

Both properties are public. Use public to make visibility explicit in declarations with modern modifiers. PHP 7.4 added typed properties.
]=],
	["while"] = [=[
Checks its condition before each iteration, so its body may never run.

```php
while (($line = fgets($stream)) !== false) {
    echo $line;
}
```

Compare against the failure sentinel when reading data that might be falsey. For a template block, use `while (...): ... endwhile;`.
]=],
	xor = [=[
Exclusive OR. The result is true when exactly one operand is truthy.

```php
$oneDeliveryMethod = ($ship xor $pickup);
```

Both operands are evaluated. Assignment binds more tightly than xor, so keep the parentheses when storing the result.
]=],
	yield = [=[
Emits a generator value and suspends the function until iteration resumes.

```php
function nonempty_lines(iterable $lines): \Generator {
    foreach ($lines as $line) {
        if (trim($line) !== '') { yield $line; }
    }
}
```

PHP 5.5 added generators. Use `yield $key => $value` to preserve a key. The function body is lazy. PHP 7.0 added yield from for delegation and return values separate from yielded values.
]=],
	["yield from"] = [=[
Delegates from one generator to an array, Traversable, or another generator. Available from PHP 7.0.

```php
function combined(iterable $first, iterable $second): \Generator {
    yield from $first;
    yield from $second;
}
```

Delegation preserves keys. Duplicate keys may overwrite values when converting to an array. With a generator as its operand, the expression evaluates to that generator's return value.
]=],
	__halt_compiler = [=[
Stops PHP compilation at its terminating semicolon so a file can carry appended data. Available from PHP 5.1.

```php
$file = fopen(__FILE__, 'rb');
fseek($file, __COMPILER_HALT_OFFSET__);
echo stream_get_contents($file);
fclose($file);
__halt_compiler();embedded data
```

Call this only in outermost file scope. Anything after the semicolon is data and is neither executed nor output automatically.
]=],
	__compiler_halt_offset__ = [=[
Byte offset of appended data in a PHP file that uses __halt_compiler().

```php
$payload = file_get_contents(__FILE__, offset: __COMPILER_HALT_OFFSET__);
__halt_compiler();embedded data
```

The constant exists only when a file uses __halt_compiler(). Seek by byte offset to avoid counting characters incorrectly in multibyte text.
]=],
	__class__ = [=[
Compile-time name of the current class, including its namespace.

```php
namespace App;
class Task {
    public function source(): string { return __CLASS__; }
}
echo (new Task())->source(); // App\Task
```

In an inherited method it identifies the declaring class. In a trait it identifies the class using the trait. Use static::class when you need the class used for the call.
]=],
	__dir__ = [=[
Compile-time directory of the current file. Available from PHP 5.3.

```php
$config = require __DIR__ . '/config.php';
```

It is equivalent to dirname(__FILE__). It follows the included file's location, independent of the working directory. Except at a filesystem root, it has no trailing separator.
]=],
	__file__ = [=[
Compile-time full path of the current file, with symlinks resolved.

```php
error_log('Read settings from ' . __FILE__);
```

Inside an included file it identifies that file, independent of the entry script or the current working directory.
]=],
	__function__ = [=[
Compile-time name of the current function. Inside a method it gives the method name alone.

```php
namespace App;
function process_order(): string { return __FUNCTION__; }
echo process_order(); // App\process_order
```

Use __METHOD__ to include a class or trait name inside a method. PHP 8.4 added source-location information to the generated names of closures.
]=],
	__line__ = [=[
Compile-time line number where this token appears.

```php
error_log(__FILE__ . ':' . __LINE__ . ' cache miss');
```

It is an integer and changes if the source is edited above it. For a caller's line, use a stack trace.
]=],
	__method__ = [=[
Compile-time class and method name, or the current function's name outside a method.

```php
class Job {
    public function run(): void { error_log(__METHOD__); }
}
(new Job())->run(); // Job::run
```

Inside a trait, it uses the trait name. An inherited method still reports its declaration context.
]=],
	__namespace__ = [=[
Compile-time name of the current namespace, or an empty string in global scope.

```php
namespace App\Events;
$eventClass = __NAMESPACE__ . '\\OrderCreated';
```

It reflects where the token appears in source. It does not change with the namespace of the caller or the active imports.
]=],
	__property__ = [=[
Compile-time property name inside a property hook. Available from PHP 8.4.

```php
class Actor {
    public string $role {
        get => __PROPERTY__;
    }
}
echo (new Actor())->role; // role
```

The value describes the declared property for that hook. It is useful when a hook needs to identify its property in a diagnostic.
]=],
	__trait__ = [=[
Compile-time trait name, including its namespace.

```php
namespace App;
trait Logs {
    public function origin(): string { return __TRAIT__; }
}
```

Within a trait, __TRAIT__ identifies the reusable definition and __CLASS__ identifies the class using it. Traits and __TRAIT__ arrived in PHP 5.4.
]=],
	bool = [=[
Scalar type with two values, true and false. Available in type declarations from PHP 7.0.

```php
function is_ready(bool $connected, bool $authorized): bool {
    return $connected && $authorized;
}
```

The string 'false' converts to true because it is nonempty and is not '0'. Use explicit parsing for Boolean data from text. The declaration spelling is bool.
]=],
	int = [=[
Scalar type for whole numbers. Int declarations arrived in PHP 7.0.

```php
function page_offset(int $page, int $size): int {
    return ($page - 1) * $size;
}
```

The supported range depends on the platform. Arithmetic overflow can produce a float, so use PHP_INT_MAX when checking bounds. The declaration spelling is int.
]=],
	float = [=[
Scalar type for floating-point numbers. Float declarations arrived in PHP 7.0.

```php
function average(int $total, int $count): float { return $total / $count; }
```

Most decimal fractions are inexact in binary. Use tolerance-based comparison for approximate calculations. A float declaration accepts ints even in strict mode.
]=],
	string = [=[
Scalar byte-string type. String declarations arrived in PHP 7.0.

```php
function label(string $name): string { return 'User: ' . $name; }
```

Byte length and character count may differ for UTF-8. Use mb_strlen or another encoding-aware operation if you need characters. String offsets use bytes.
]=],
	object = [=[
Accepts any object, independent of its class or interfaces. Available as a type from PHP 7.2.

```php
function object_type(object $value): string { return get_class($value); }
```

Arrays and scalar values fail the declaration. Use a class or interface declaration when the function needs specific methods.
]=],
	iterable = [=[
Accepts either an array or an object implementing Traversable. Available from PHP 7.1.

```php
function total(iterable $amounts): int {
    $sum = 0;
    foreach ($amounts as $amount) { $sum += $amount; }
    return $sum;
}
```

A generator may be consumed by iteration and cannot generally restart. PHP 8.2 models iterable as the built-in alias of the union of array and Traversable.
]=],
	mixed = [=[
Accepts any PHP value, including null and resources. Available as a declaration from PHP 8.0.

```php
function printable(mixed $value): string {
    return is_scalar($value) ? (string) $value : get_debug_type($value);
}
```

The type already includes null and every other value type, so nullable mixed and unions with mixed are invalid. Narrow the value before operations requiring a specific type.
]=],
	void = [=[
Return-only type for a procedure with no return value. Available from PHP 7.1.

```php
function flush_cache(bool $enabled): void {
    if (!$enabled) { return; }
    clear_cache();
}
```

A bare return or implicit fallthrough is valid. Returning an expression, including explicit null, is invalid.
]=],
	never = [=[
Return-only type for a function that cannot return normally. Available from PHP 8.1.

```php
function fail(string $reason): never {
    throw new \RuntimeException($reason);
}
```

Throwing, exiting, or looping forever meets the contract. Reaching the end is an error. A never return can replace a broader inherited return type.
]=],
	["false"] = [=[
Boolean false value. It also has a literal type that accepts only false.

```php
function find_position(string $text): int|false {
    return strpos($text, ':');
}
```

PHP 8.0 allowed false in unions, and PHP 8.2 made it standalone. Use strict comparison when 0 is a valid result. To allow both Boolean values, use bool.
]=],
	["true"] = [=[
Boolean true value. PHP 8.2 also added it as a literal type.

```php
function enable_logging(): true {
    start_logging();
    return true;
}
```

The literal type represents a definite success outcome. Use bool if the return value can be either true or false.
]=],
	null = [=[
The absence-of-value literal. It can also be used as a type.

```php
function normalize(?string $name): ?string {
    return $name === null ? null : trim($name);
}
```

PHP 7.1 added ?T, 8.0 added explicit unions, and 8.2 added standalone null. PHP 8.4 deprecates implicitly nullable parameters such as `string $name = null`. Declare the nullability explicitly.
]=],
	self = [=[
Refers to the class or interface where the code is declared.

```php
class Label {
    public static function make(): self { return new self(); }
}
```

Inside an inherited method, self resolves to the declaring class. Use static for late static binding when the class used to make the call should determine the result.
]=],
	parent = [=[
Refers to the immediate parent of the declaring class.

```php
class FileLogger extends Logger {
    public function __construct(string $path) {
        parent::__construct($path);
    }
}
```

A child constructor does not automatically call the parent's constructor. Parent requires a class with a parent and can also name that parent in a type declaration.
]=],
}

function M.under_cursor(line, col)
	for start, word, finish in line:gmatch("()([%a_][%w_]*)()") do
		local keyword = word:lower()
		if keyword == "yield" then
			local from_start, from_word, from_finish = line:match("^%s+()([fF][rR][oO][mM])%f[^%w_]()", finish)
			if from_start and (col + 1 < finish or col + 1 >= from_start) then
				word = word .. " " .. from_word
				keyword = "yield from"
				finish = from_finish
			end
		end
		if col + 1 >= start and col + 1 < finish then
			local before = line:sub(1, start - 1)
			if
				before:match("[$\\]$")
				or (before:match("[%->:]%s*$") and not (keyword == "class" and before:match("::%s*$")))
			then
				return
			end
			local description = docs[keyword]
			if description then
				local lines = { "### " .. word, "" }
				return vim.list_extend(lines, vim.split(description, "\n", { trimempty = true }))
			end
		end
	end
end

return M
