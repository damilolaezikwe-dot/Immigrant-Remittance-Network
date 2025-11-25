
import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const sender = accounts.get("wallet_1")!;
const recipient = accounts.get("wallet_2")!;

describe("transfer-router contract", () => {
  it("registers a corridor and returns it via get-corridor", () => {
    const register = simnet.callPublicFn(
      "transfer-router",
      "register-corridor",
      [
        Cl.stringAscii("USD-NGN"),
        Cl.stringAscii("USD"),
        Cl.stringAscii("NGN"),
        Cl.uint(100),
        Cl.uint(200),
      ],
      sender
    );

    expect(register.result).toBeOk(Cl.bool(true));

    const { result } = simnet.callReadOnlyFn(
      "transfer-router",
      "get-corridor",
      [Cl.stringAscii("USD-NGN")],
      sender
    );

    expect(result).toBeSome();
    expect(result).toMatchObject({
      value: {
        "base-asset": Cl.stringAscii("USD"),
        "quote-asset": Cl.stringAscii("NGN"),
        "fee-bps": Cl.uint(100),
        "fx-bps": Cl.uint(200),
      },
    });
  });

  it("quotes and creates a remittance, then allows the recipient to claim it", () => {
    // Ensure the corridor exists
    simnet.callPublicFn(
      "transfer-router",
      "register-corridor",
      [
        Cl.stringAscii("EUR-GHS"),
        Cl.stringAscii("EUR"),
        Cl.stringAscii("GHS"),
        Cl.uint(50),
        Cl.uint(150),
      ],
      sender
    );

    const quote = simnet.callPublicFn(
      "transfer-router",
      "quote-remittance",
      [Cl.stringAscii("EUR-GHS"), Cl.uint(10_000)],
      sender
    );

    expect(quote.result).toBeOk(
      Cl.tuple({
        payout: Cl.uint(10_000 - 100 - 150),
        fee: Cl.uint(100),
        spread: Cl.uint(150),
      })
    );

    const create = simnet.callPublicFn(
      "transfer-router",
      "create-remittance",
      [Cl.stringAscii("EUR-GHS"), recipient, Cl.uint(10_000)],
      sender
    );

    expect(create.result).toBeOk();
    const remittanceId = create.result.expectOk().value;

    const created = simnet.callReadOnlyFn(
      "transfer-router",
      "get-remittance-status",
      [remittanceId],
      sender
    );

    // STATUS-PENDING = u0
    expect(created.result).toBeOk(Cl.uint(0));

    const claim = simnet.callPublicFn(
      "transfer-router",
      "claim-remittance",
      [remittanceId],
      recipient
    );

    expect(claim.result).toBeOk(Cl.bool(true));

    const claimed = simnet.callReadOnlyFn(
      "transfer-router",
      "get-remittance-status",
      [remittanceId],
      sender
    );

    // STATUS-CLAIMED = u1
    expect(claimed.result).toBeOk(Cl.uint(1));
  });

  it("only the original sender can cancel a pending remittance", () => {
    simnet.callPublicFn(
      "transfer-router",
      "register-corridor",
      [
        Cl.stringAscii("USD-GHS"),
        Cl.stringAscii("USD"),
        Cl.stringAscii("GHS"),
        Cl.uint(0),
        Cl.uint(0),
      ],
      sender
    );

    const create = simnet.callPublicFn(
      "transfer-router",
      "create-remittance",
      [Cl.stringAscii("USD-GHS"), recipient, Cl.uint(5_000)],
      sender
    );

    const remittanceId = create.result.expectOk().value;

    const cancelByRecipient = simnet.callPublicFn(
      "transfer-router",
      "cancel-remittance",
      [remittanceId],
      recipient
    );

    expect(cancelByRecipient.result).toBeErr();

    const cancelBySender = simnet.callPublicFn(
      "transfer-router",
      "cancel-remittance",
      [remittanceId],
      sender
    );

    expect(cancelBySender.result).toBeOk(Cl.bool(true));

    const status = simnet.callReadOnlyFn(
      "transfer-router",
      "get-remittance-status",
      [remittanceId],
      sender
    );

    // STATUS-CANCELLED = u2
    expect(status.result).toBeOk(Cl.uint(2));
  });
});
