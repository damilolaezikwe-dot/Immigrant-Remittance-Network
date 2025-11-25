
import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;
const wallet2 = accounts.get("wallet_2")!;

describe("identity-compliance contract", () => {
  it("registers a new identity and reads it back", () => {
    const register = simnet.callPublicFn(
      "identity-compliance",
      "register-identity",
      [Cl.stringAscii("alice-id"), Cl.stringAscii("meta-1")],
      wallet1
    );

    expect(register.result).toBeOk(Cl.bool(true));

    const { result } = simnet.callReadOnlyFn(
      "identity-compliance",
      "get-identity",
      [Cl.stringAscii("alice-id")],
      wallet1
    );

    expect(result).toBeSome();
    expect(result).toMatchObject({
      value: {
        owner: wallet1,
        "metadata-hash": Cl.stringAscii("meta-1"),
        "kyc-verified": Cl.bool(false),
        blocked: Cl.bool(false),
      },
    });
  });

  it("allows admin to set KYC and blocked flags when admin is configured", () => {
    const setAdmin = simnet.callPublicFn(
      "identity-compliance",
      "set-admin",
      [deployer],
      deployer
    );

    expect(setAdmin.result).toBeOk(Cl.bool(true));

    simnet.callPublicFn(
      "identity-compliance",
      "register-identity",
      [Cl.stringAscii("bob-id"), Cl.stringAscii("meta-2")],
      wallet2
    );

    const kyc = simnet.callPublicFn(
      "identity-compliance",
      "set-kyc-status",
      [Cl.stringAscii("bob-id"), Cl.bool(true)],
      deployer
    );

    expect(kyc.result).toBeOk(Cl.bool(true));

    const block = simnet.callPublicFn(
      "identity-compliance",
      "set-blocked",
      [Cl.stringAscii("bob-id"), Cl.bool(true)],
      deployer
    );

    expect(block.result).toBeOk(Cl.bool(true));

    const isAllowed = simnet.callReadOnlyFn(
      "identity-compliance",
      "is-allowed",
      [Cl.stringAscii("bob-id")],
      wallet1
    );

    expect(isAllowed.result).toBeOk(Cl.bool(false));
  });

  it("lets identity owner update metadata and forbids non-owner when no admin is set", () => {
    const reg = simnet.callPublicFn(
      "identity-compliance",
      "register-identity",
      [Cl.stringAscii("carol-id"), Cl.stringAscii("meta-0")],
      wallet1
    );

    expect(reg.result).toBeOk(Cl.bool(true));

    const updateByOther = simnet.callPublicFn(
      "identity-compliance",
      "update-metadata",
      [Cl.stringAscii("carol-id"), Cl.stringAscii("meta-other")],
      wallet2
    );

    expect(updateByOther.result).toBeErr();

    const updateByOwner = simnet.callPublicFn(
      "identity-compliance",
      "update-metadata",
      [Cl.stringAscii("carol-id"), Cl.stringAscii("meta-1")],
      wallet1
    );

    expect(updateByOwner.result).toBeOk(Cl.bool(true));

    const { result } = simnet.callReadOnlyFn(
      "identity-compliance",
      "get-identity",
      [Cl.stringAscii("carol-id")],
      wallet1
    );

    expect(result).toBeSome();
    expect(result).toMatchObject({
      value: {
        owner: wallet1,
        "metadata-hash": Cl.stringAscii("meta-1"),
      },
    });
  });
});
