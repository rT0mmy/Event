<div align="center">
	<h1 style="color:blue;text-align:center">Event</h1>
	<p> Fast & Lightweight Luau scriptevent </p>
  
  ![Luau](https://img.shields.io/badge/Lua-2C2D72?style=for-the-badge&logo=lua&logoColor=white)
  <br><br>
  
  <img src="https://img.shields.io/github/forks/rT0mmy/Event?style=for-the-badge">

  <img src="https://img.shields.io/github/stars/rT0mmy/Event?style=for-the-badge">

  <img src="https://img.shields.io/github/issues/rT0mmy/Event?style=for-the-badge">

  <img src="https://img.shields.io/github/issues-pr/rT0mmy/Event?style=for-the-badge">

  <img src="https://img.shields.io/github/license/rT0mmy/Event?style=for-the-badge">
</div>

<br><br><br><br>

## Why Event?
Event is an API meticulously crafted to simplify event management, making your code more readable, maintainable, and responsive;
It's lightweight and straightforward structure makes it extremly easy to implement into your workflow.

Event offers intuitive and clean API structure, designed to minimize complexity while maximizing functionality.

_Empower your projects with the blazing fast **Event**_
 <img src="https://cdn.discordapp.com/attachments/1110985524786761854/1209193400922935306/image.png?ex=65e6081c&is=65d3931c&hm=169d5f92420ee7f5440f2a0f02c156937735764fb1f6189ed43f71e3fdb4ac6a&">


<br><br><br>

## API

```lua
local Event = require(...)
```

<br><br>

> Creating a new ```EventObject```
```lua
Event<T...>() -> Event<T...>
```
```lua
local newEvent = Event()

-- fully typed: Fire, Connect and Wait are checked against the parameter types
local damaged: Event.Event<number, string> = Event()
```

<br><br>

> Creating a new ```Connection``` for the specified ```Event```

```lua
EventObject:Connect(Callback: (T...) -> ()) -> Connection<T...>
```
```lua
local newConnection = EventObject:Connect(function(a: number, b: number)
	print(a + b)
end)
```

<br><br>

> Creating a new single-use ```Connection``` for the specified ```Event```

```lua
EventObject:Once(Callback: (T...) -> ()) -> Connection<T...>
```
```lua
local newConnection = EventObject:Once(function(a: number, b: number)
	print(a + b)
end)
```

<br><br>

> Creating a new asynchronous ```Connection``` for the specified ```Event```, thus yielding the runtime code until the event is triggered.
> An optional  ```timeout``` argument defines how long the code will yield until the Wait method is terminated and therefore fails.

```lua
EventObject:Wait(timeout: number?) -> T...
```
```lua
local a, b = EventObject:Wait(2) -- returns the fired values, or nothing if the timeout elapsed
print(a, b)
```

<br><br>

> Disconnects the ```Connection``` from Event. ```Connection.Connected``` tells whether it is still connected.

```lua
ConnectionObject:Disconnect() -> ()
```
```lua
newConnection:Disconnect()
print(newConnection.Connected) -- false
```

<br><br>

> Fires the event, triggering all ```Connection```s (Callbacks) in the order they were connected.
> Each callback runs in its own (reused) thread, so a callback may yield without blocking the others.

```lua
EventObject:Fire(T...) -> ()
```
```lua
EventObject:Fire("Hello World!", "\n Luau is great!")
```

<br><br>

> Disconnects all ```Connection```s; the ```Event``` remains usable

```lua
EventObject:DisconnectAll() -> ()
```

<br><br>

> Destroys ```Event```, therefore also disconnects all ```Connection```s

```lua
EventObject:Destroy() -> ()
```
```lua
EventObject:Destroy()
```

<br><br><br>

## API Sample Demo


```lua
local Event = require(...)

local newEvent = Event()
local newEventConnection = newEvent:Connect(function(...: string)
    print(...)
end)

newEvent:Fire("Hello", "World") -- // -> Hello World

newEventConnection:Disconnect()
newEvent:Fire("Hello", "World 2") -- // Doesn't print "Hello World 2", because the ConnectionObject "newEventConnection" was disconnected beforehand.

```
<br>

```lua
local Event = require(...)

local EventProcessAB = Event()

function ProcessAB()
	local v = EventProcessAB:Wait(4)
	
	if v then
		print('A + B = '..v)
	else
		print('failed to deliver :(')
	end
end


```

<br>

```lua

-- Script A

local Event = require(...)

local ClientEvents = {
	onClientDead = Event(),
	onClientDamaged = Event(),
	onClientStatusChanged = Event()
}

return ClientEvents

-- Script B

local ClientEvents = require(ScriptA...)

local function TakeDamage(n)
	...
	ClientEvents.onClientDamaged:Fire(n)
	if Client.Health <= 0 then
		ClientEvents.onClientDead:Fire()
	end
	...
end

```


